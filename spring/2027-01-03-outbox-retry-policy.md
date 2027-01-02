# 2027-01-03 · 실패한 알림은 언제 다시 보내고 언제 멈출까?

[지난 글](2027-01-02-outbox-worker-claim.md)에서는 작업자가 멈추면 30초 뒤 다른 작업자가 알림을 맡을 수 있게 했습니다. 그런데 수신 주소가 잘못된 알림도 계속 넘겨받으면 같은 실패가 반복됩니다.

이번 예제에서는 일시적인 연결 실패에 **첫 시도 1회와 재시도 최대 3회**를 허용합니다. 수신 주소 오류처럼 입력을 고쳐야 하는 경우에는 바로 자동 발송을 멈춥니다.

## Java 21로 다음 시도 시각 정하기

매번 즉시 실패한다고 가정하고, 첫 시각을 100초로 두었습니다. 매번 대기 시간을 두 배로 늘리는 지수 백오프를 적용합니다.

| 시도 | 실패 시각 | 대기 시간 | 다음 발송 가능 시각 |
| --- | --- | --- | --- |
| 최초 | 100초 | 5초 | 105초 |
| 재시도 1 | 105초 | 10초 | 115초 |
| 재시도 2 | 115초 | 20초 | 135초 |
| 재시도 3 | 135초 | 자동 재시도 종료 | DEAD |

```java
record RetryPlan(String status, long nextAt) {
    static RetryPlan afterFailure(int attempt, boolean retryable, long failedAt) {
        if (attempt < 1) {
            throw new IllegalArgumentException("시도 번호는 1부터 시작합니다");
        }
        if (!retryable || attempt >= 4) {
            return new RetryPlan("DEAD", 0);
        }
        long delay = 5L << (attempt - 1);
        return new RetryPlan("PENDING", failedAt + delay);
    }
}
```

`5L << (attempt - 1)`은 5초를 시작으로 시도 번호가 하나 늘 때마다 대기 시간을 두 배로 만듭니다. 실제로는 실패가 확인된 시각에 이 값을 더합니다. `DEAD`는 자동 재시도를 중단하고 확인을 기다리는 상태입니다.

## Spring 작업자가 재시도 시각을 지키게 하기

[아웃박스 테이블](2026-12-31-transactional-outbox.md)에 선점 횟수와 다음 발송 가능 시각을 추가합니다. 시각은 유닉스 초 단위이고 0은 대기 시간이 없다는 뜻입니다.

```sql
ALTER TABLE notification_outbox ADD COLUMN attempt_count INT NOT NULL DEFAULT 0;
ALTER TABLE notification_outbox ADD COLUMN next_attempt_at BIGINT NOT NULL DEFAULT 0;
```

작업 후보 조회와 선점 쿼리 `CLAIM`에 같은 횟수·시각 조건을 적용합니다. 선점할 때 조회해 둔 횟수까지 비교하면 다른 작업자가 이미 처리한 이전 조회 결과를 걸러낼 수 있습니다.

```sql
UPDATE notification_outbox
SET status = 'SENDING', claim_token = ?, lease_until = ?,
    attempt_count = attempt_count + 1
WHERE message_id = ? AND attempt_count = ? AND attempt_count < 4
  AND ((status = 'PENDING' AND next_attempt_at <= ?)
       OR (status = 'SENDING' AND lease_until <= ?));
```

발송 실패를 기록하는 `FAIL` 쿼리는 현재 작업자의 토큰을 확인합니다. 인계가 끝난 뒤 늦게 도착한 실패 결과는 새 작업을 덮어쓸 수 없습니다.

```sql
UPDATE notification_outbox
SET status = ?, next_attempt_at = ?, claim_token = NULL, lease_until = NULL
WHERE message_id = ? AND status = 'SENDING' AND claim_token = ?;
```

지난 글의 `deliver`에서 `now`와 `token`을 만든 다음 실행할 코드입니다. `Job`에 조회 당시의 `attemptCount`를 추가하고, 알림 클라이언트가 전송 오류를 예제용 `NotificationException`으로 분류한다고 가정합니다. 성공 시에는 기존 `FINISH` 쿼리를 사용합니다.

```java
int before = job.attemptCount();
int claimed = jdbc.update(CLAIM, token, now + 30, job.messageId(), before, now, now);
if (claimed != 1) {
    return;
}

try {
    notifications.sendAudioCompleted(job.eventId(), job.messageId());
} catch (NotificationException e) {
    var plan = RetryPlan.afterFailure(before + 1, e.isRetryable(),
            clock.instant().getEpochSecond());
    jdbc.update(FAIL, plan.status(), plan.nextAt(), job.messageId(), token);
    return;
}
jdbc.update(FINISH, job.messageId(), token);
```

## 네 번째 시도 도중 서버가 멈추면?

실패를 기록하기 전에 서버가 멈춰도 횟수에 포함하려고 선점 시점에 카운트를 올렸습니다. 이때 마지막 선점이 만료되면 다음 작업자가 맡을 수 없으므로 아래 정리 쿼리를 주기적으로 실행합니다.

```sql
UPDATE notification_outbox
SET status = 'DEAD', claim_token = NULL, lease_until = NULL, next_attempt_at = 0
WHERE status = 'SENDING' AND attempt_count >= 4 AND lease_until <= ?;
```

전송 직후 서버가 멈춘 경우 수신 측은 이미 알림을 받았을 수 있습니다. 재처리할 때는 기존 메시지 ID로 수신 기록을 확인하고 중복을 걸러야 합니다.

## 직접 확인한 결과

- Java 21에서 일시 오류의 다음 시각은 105초, 115초, 135초였고 네 번째 실패는 `DEAD`였습니다. 영구 오류는 첫 실패부터 `DEAD`였습니다.
- SQLite에서 각 예정 시각 1초 전에는 선점한 행이 0개, 정각에는 1개였습니다. 두 번째 시도에 성공한 작업은 `SENT`로 남았고 이전 작업자의 토큰으로는 상태를 바꿀 수 없었습니다.
- 네 번째 선점이 220초에 만료되는 경우 219초에는 정리 대상이 0건, 220초에는 1건이었습니다. 다섯 번째 선점은 차단됐습니다.

Spring과 MySQL을 연결한 통합 테스트는 아직 실행하지 않았습니다. 다음에는 알림 여러 건이 한 시각에 몰리지 않도록 재시도 간격에 무작위 지연을 더해 봅니다.

## 참고 자료

- [AWS 재시도와 백오프 패턴](https://docs.aws.amazon.com/prescriptive-guidance/latest/cloud-design-patterns/retry-backoff.html)
- [Spring JdbcTemplate](https://docs.spring.io/spring-framework/docs/current/javadoc-api/org/springframework/jdbc/core/JdbcTemplate.html)
