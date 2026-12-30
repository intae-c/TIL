# 2026-12-31 · DB 커밋 직후 알림 전송이 실패하면 어떻게 다시 보낼까?

[지난 글](2026-12-30-rollback-handoff-test.md)에서는 커밋한 요청만 알림을 보내도록 했습니다. 그런데 현관 이벤트 42번을 `COMPLETED`로 저장한 직후 서버가 멈추면 어떻게 될까요? 기기가 완료 요청을 다시 보내도 [기존 서비스](2026-12-21-transactional-event-listener.md)는 이미 완료된 이벤트를 건너뜁니다.

이때 다시 시도할 작업은 **42번의 완료 알림 전송**입니다. 트랜잭셔널 아웃박스 패턴은 상태를 변경하는 트랜잭션 안에 발송할 작업도 함께 저장합니다. 서버가 재시작하면 작업자가 미발송 목록을 읽어 이어서 처리할 수 있습니다.

## Spring에서 완료 상태와 발송 작업을 함께 저장하기

이 예제에서는 방문 한 건당 음성 완료 알림을 한 번만 보냅니다. 메시지 ID는 `audio-completed:42`처럼 정하고 재시도에도 같은 값을 씁니다.

```sql
CREATE TABLE notification_outbox (
    message_id VARCHAR(80) PRIMARY KEY,
    event_id BIGINT NOT NULL,
    status VARCHAR(10) NOT NULL
);
```

기존 `DoorEventService`에 `JdbcTemplate jdbc`를 주입합니다. JPA와 JDBC가 같은 데이터 소스와 트랜잭션을 사용하도록 설정하고, 기존 알림 이벤트 발행 부분을 아래 INSERT로 교체합니다.

```java
@Transactional
public void complete(long eventId) {
    DoorEvent event = repository.findByIdForUpdate(eventId)
            .orElseThrow(() -> new EventNotFoundException(eventId));
    if (!event.isWaitingAudio()) {
        return;
    }

    event.complete();
    jdbc.update("""
            INSERT INTO notification_outbox (message_id, event_id, status)
            VALUES (?, ?, 'PENDING')
            """, "audio-completed:" + eventId, eventId);
}
```

작업 저장 중 `DataAccessException`이 메서드 밖으로 전파되면 기본 설정에서 상태 변경도 롤백됩니다. 커밋 후에 실행되는 `AFTER_COMMIT` 리스너에서 작업을 저장하면 커밋과 저장 사이에 서버가 멈출 수 있습니다.

## 알림을 보낸 뒤에만 SENT 기록하기

단일 작업자가 주기적으로 `PENDING` 행을 읽어 아래 메서드를 호출한다고 가정합니다. 알림 클라이언트는 수신 측의 성공 응답을 확인하면 반환하고, 실패하면 예외를 던집니다.

```java
record Job(String messageId, long eventId) {}

void deliver(Job job) {
    notifications.sendAudioCompleted(job.eventId(), job.messageId());
    outbox.markSent(job.messageId());
}
```

`markSent`는 아래 SQL을 별도 트랜잭션에서 실행합니다. 전송이나 기록에 실패해 작업이 `PENDING`으로 남으면 다음 조회 때 같은 메시지 ID로 재시도합니다.

```sql
UPDATE notification_outbox SET status = 'SENT'
WHERE message_id = ? AND status = 'PENDING';
```

## 실패를 넣어 확인한 결과

**SQLite 3.55.0**에서 상태 변경과 작업 추가를 한 트랜잭션으로 묶었습니다. INSERT를 강제로 실패시키자 상태는 `WAITING_AUDIO`로 돌아갔고 작업은 0건이었습니다. 실패 조건을 제거하고 같은 완료 요청을 두 번 처리한 뒤 DB 연결을 다시 열자 `COMPLETED`와 `PENDING` 작업 1건이 남았습니다.

**Java 21**에서는 위 `deliver`에 모의 알림 클라이언트와 저장소를 연결했습니다. 모의 수신기는 처리한 메시지 ID를 `HashSet`에 기록했습니다.

| 시도 | 발생한 일 | 작업 상태 | 수신 측 누적 처리 건수 |
| --- | --- | --- | --- |
| 1 | 수신 전 전송 실패 | PENDING | 0 |
| 2 | 수신 성공 후 SENT 저장 실패 | PENDING | 1 |
| 3 | 수신 측이 같은 ID를 확인해 중복 처리 생략, SENT 저장 성공 | SENT | 1 |

두 번째 시도에서 이미 알림이 전달됐는데도 작업자는 세 번째 요청을 보냈습니다. 아웃박스의 기본 키는 같은 작업의 중복 저장을 막습니다. 재전송 때도 알림이 한 번만 처리되려면 수신 측이 메시지 ID를 기억하고 중복을 걸러야 합니다.

Spring과 MySQL을 연결한 통합 테스트는 아직 실행하지 않았습니다. 다음에는 작업자 두 개가 같은 `PENDING` 행을 동시에 읽을 때 발송을 어떻게 나눌지 살펴봅니다.

## 참고 자료

- [Spring 트랜잭션 이벤트](https://docs.spring.io/spring-framework/reference/data-access/transaction/event.html) · [JpaTransactionManager와 JDBC](https://docs.spring.io/spring-framework/docs/current/javadoc-api/org/springframework/orm/jpa/JpaTransactionManager.html)
- [AWS 트랜잭셔널 아웃박스 패턴](https://docs.aws.amazon.com/prescriptive-guidance/latest/cloud-design-patterns/transactional-outbox.html)
