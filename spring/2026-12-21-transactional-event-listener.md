# 2026-12-21 · Spring에서 DB 커밋이 끝난 뒤에만 알림 보내기

[이전 기록](2026-12-19-jpa-pessimistic-locking.md)에서는 음성 처리 완료와 만료 작업이 같은 현관 이벤트를 수정할 때 비관적 락을 사용했습니다. 이번에는 완료 처리가 롤백됐는데도 사용자에게 완료 알림이 가는 상황을 막아 봅니다.

## 완료 상태를 기록하고 이벤트 발행하기

현관 이벤트가 `WAITING_AUDIO`일 때만 완료 상태로 바꾸고, 알림에 필요한 ID를 애플리케이션 이벤트에 담습니다. 다음 코드는 기존 `DoorEventRepository`와 알림 클라이언트를 사용하는 학습용 예제입니다.

```java
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

record AudioCompleted(long eventId) {}

@Service
class DoorEventService {
    private final DoorEventRepository repository;
    private final ApplicationEventPublisher events;

    DoorEventService(DoorEventRepository repository, ApplicationEventPublisher events) {
        this.repository = repository;
        this.events = events;
    }

    @Transactional
    public void complete(long eventId) {
        DoorEvent event = repository.findByIdForUpdate(eventId)
                .orElseThrow(() -> new EventNotFoundException(eventId));

        if (event.isWaitingAudio()) {
            event.complete();
            events.publishEvent(new AudioCompleted(eventId));
        }
    }
}
```

## 커밋이 성공한 뒤에만 알림 전송하기

```java
import org.springframework.stereotype.Component;
import org.springframework.transaction.event.TransactionPhase;
import org.springframework.transaction.event.TransactionalEventListener;

@Component
class AudioCompletedListener {
    private final NotificationClient notifications;

    AudioCompletedListener(NotificationClient notifications) {
        this.notifications = notifications;
    }

    @TransactionalEventListener(phase = TransactionPhase.AFTER_COMMIT)
    public void sendNotification(AudioCompleted event) {
        notifications.sendAudioCompleted(event.eventId());
    }
}
```

| 상황 | DB 상태 | 알림 동작 |
| --- | --- | --- |
| 완료 처리 후 커밋 성공 | `COMPLETED` | 리스너가 전송 시도 |
| 이벤트 발행 후 트랜잭션 롤백 | 기존 상태 유지 | 리스너 실행 생략 |
| 커밋 후 알림 전송 실패 | `COMPLETED` 유지 | 자동 재시도 없음 |

`AFTER_COMMIT`은 기본 단계입니다. 활성 트랜잭션 밖에서 발행한 이벤트는 기본 설정(`fallbackExecution = false`)에서 이 리스너에 전달되지 않습니다.

커밋 이후에 실행해도 외부 알림 응답을 기다리는 동안 요청 처리가 길어질 수 있습니다. 전송 누락을 복구해야 하면 상태 변경과 발송 작업을 같은 DB 트랜잭션에 저장하고 별도 작업자가 재시도하는 아웃박스 패턴을 검토합니다.

### 실습에서 확인할 것

Spring 통합 테스트에서 서비스 호출을 실제 커밋까지 완료하고 알림 클라이언트 호출을 확인합니다. 별도의 롤백 사례에서는 이벤트를 발행한 뒤 트랜잭션을 롤백하고 클라이언트가 호출되지 않았는지 확인합니다. 테스트 메서드 자체에 `@Transactional`을 붙여 기본 롤백으로 끝내면 커밋 성공 사례를 검증할 수 없습니다.

- [Spring Framework의 트랜잭션 이벤트 문서](https://docs.spring.io/spring/reference/data-access/transaction/event.html)
- [TransactionalEventListener API](https://docs.spring.io/spring-framework/docs/current/javadoc-api/org/springframework/transaction/event/TransactionalEventListener.html)
