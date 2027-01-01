# 2027-01-02 · 두 작업자가 같은 알림을 읽으면 누가 발송할까?

[지난 글](2026-12-31-transactional-outbox.md)에서는 발송할 알림을 DB에 저장하고 작업자 하나가 처리했습니다. 작업자를 두 개로 늘리면 A와 B가 모두 `audio-completed:42`를 `PENDING` 상태로 읽을 수 있습니다. 둘 다 알림을 보낸 뒤 `SENT`로 바꾸면 이미 두 번 전송한 셈입니다.

이번에는 **발송 전에 조건부 UPDATE로 한 행을 변경한 작업자만** 알림을 보냅니다.

## 작업을 맡을 때마다 새 토큰 발급하기

메시지 ID는 재시도해도 같은 값을 씁니다. 반면 `claim_token`은 이번에 작업을 맡은 쪽을 구분하기 위해 매번 새로 만듭니다. `lease_until`은 다른 작업자가 인계받을 수 있는 시각을 유닉스 초 단위로 저장합니다.

```sql
ALTER TABLE notification_outbox ADD COLUMN claim_token VARCHAR(36);
ALTER TABLE notification_outbox ADD COLUMN lease_until BIGINT;
```

작업자는 대기 중인 행과 기한이 지난 발송 중인 행을 조회합니다. 아래 `CLAIM` 쿼리를 실행할 때도 같은 조건을 검사합니다. 먼저 선점한 작업자가 멈추더라도 기한이 지나면 다른 작업자가 다시 맡을 수 있습니다.

```sql
UPDATE notification_outbox
SET status = 'SENDING', claim_token = ?, lease_until = ?
WHERE message_id = ?
  AND (status = 'PENDING'
       OR (status = 'SENDING' AND lease_until <= ?));
```

발송 성공 뒤 실행하는 `FINISH` 쿼리는 현재 토큰까지 확인합니다. A가 늦게 돌아와도 B가 새로 맡은 작업을 완료로 바꿀 수 없습니다.

```sql
UPDATE notification_outbox
SET status = 'SENT', claim_token = NULL, lease_until = NULL
WHERE message_id = ? AND status = 'SENDING' AND claim_token = ?;
```

## Spring JdbcTemplate에서 변경한 행 수 확인하기

지난 글의 `Job`과 알림 클라이언트를 사용합니다. `CLAIM`과 `FINISH`는 위 SQL을 담은 문자열 상수입니다. 이 예제에서는 각 UPDATE를 자동 커밋하고 외부 알림 호출은 트랜잭션 밖에서 실행합니다.

```java
void deliver(Job job) {
    long now = clock.instant().getEpochSecond();
    String token = UUID.randomUUID().toString();
    int claimed = jdbc.update(CLAIM, token, now + 30, job.messageId(), now);
    if (claimed != 1) {
        return;
    }

    notifications.sendAudioCompleted(job.eventId(), job.messageId());
    int finished = jdbc.update(FINISH, job.messageId(), token);
    if (finished == 0) {
        log.warn("발송 완료 기록 생략, 작업 소유권 변경 가능성 {}", job.messageId());
    }
}
```

30초는 예제용입니다. 두 작업자의 시계가 일치한다고 가정했습니다. 전송이 30초를 넘겨 B가 작업을 넘겨받으면 A와 B가 모두 외부 API를 호출할 수 있습니다. 토큰은 DB의 완료 기록을 보호합니다. 수신 측은 같은 메시지 ID를 중복 처리하지 않도록 해야 합니다.

## 직접 확인한 결과

- **Java 21**에서 두 스레드를 `CyclicBarrier`로 맞추고, `AtomicReference.compareAndSet`으로 선점을 흉내 낸 모의 저장소에 위 메서드를 연결했습니다. 100회 모두 모의 알림 호출과 완료 기록이 각각 1회였습니다.
- **SQLite 3.55.0**에서 두 연결이 같은 `PENDING` 행을 읽은 뒤 위 선점 SQL을 실행했습니다. 100회 모두 한쪽은 1행, 다른 쪽은 0행을 변경했습니다.

42번 알림을 100초에 선점하고 기한을 130초로 설정한 뒤, 서로 다른 토큰으로 인계 과정을 확인했습니다.

| 시각 | 실행한 작업 | 변경한 행 수 |
| --- | --- | --- |
| 129초 | B가 기한 전에 선점 시도 | 0 |
| 130초 | B가 새 토큰으로 선점 | 1 |
| 인계 후 | A가 이전 토큰으로 완료 시도 | 0 |
| 인계 후 | B가 새 토큰으로 완료 처리 | 1 |
| 170초 | 이미 발송한 행에 다시 선점 시도 | 0 |

Spring과 MySQL을 연결한 통합 테스트는 아직 실행하지 않았습니다. 다음에는 반복해서 실패하는 알림의 재시도 간격과 중단 기준을 살펴봅니다.

## 참고 자료

- [Spring JdbcTemplate](https://docs.spring.io/spring-framework/docs/current/javadoc-api/org/springframework/jdbc/core/JdbcTemplate.html)
- [Java 21 AtomicReference](https://docs.oracle.com/en/java/javase/21/docs/api/java.base/java/util/concurrent/atomic/AtomicReference.html)
- [MySQL InnoDB 트랜잭션 격리 수준](https://dev.mysql.com/doc/refman/8.4/en/innodb-transaction-isolation-levels.html)
