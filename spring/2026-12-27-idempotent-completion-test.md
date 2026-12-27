# 2026-12-27 · Spring Boot에서 같은 완료 요청을 두 번 보내도 알림은 한 번만 갈까?

현관 기기가 음성 처리 완료를 요청했습니다. 서버는 DB에 결과를 저장하고 알림을 보냈지만, 응답이 기기에 도착하기 전에 연결이 끊겼습니다. 기기가 같은 요청을 다시 보내면 집주인은 알림을 몇 번 받을까요?

[지난 글](2026-12-24-transactional-event-test.md)에서는 알림이 커밋 이후에 호출되는지 살펴봤습니다. 이번에는 [완료 서비스](2026-12-21-transactional-event-listener.md)를 두 번 호출해 **저장된 상태와 알림 호출 횟수**를 함께 검증합니다.

## 두 번째 요청에서 달라지는 점

| 요청 | 조회한 상태 | 처리 후 상태 | 누적 알림 호출 |
| --- | --- | --- | --- |
| 첫 번째 | `WAITING_AUDIO` | `COMPLETED` | 1회 |
| 재시도 | `COMPLETED` | `COMPLETED` | 1회 |

`AFTER_COMMIT`은 이벤트를 처리할 시점을 정합니다. 두 요청이 각각 이벤트를 발행하고 커밋하면 리스너도 두 번 실행될 수 있습니다. 그래서 서비스는 `isWaitingAudio()`가 참일 때만 상태를 변경하고 `AudioCompleted`를 발행합니다.

## Spring Boot 통합 테스트 예제

Spring Framework 6.2 이상과 테스트 전용 DB를 사용합니다. `DoorEvent.waitingAudio()`는 대기 상태의 새 엔티티를 만드는 예제용 팩토리입니다. 이전 글의 동기식 리스너를 사용하고, 외부 알림 클라이언트만 목 객체로 교체합니다.

```java
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.bean.override.mockito.MockitoBean;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoMoreInteractions;

@SpringBootTest
class DoorEventCompletionTest {
    @Autowired
    DoorEventService service;

    @Autowired
    DoorEventRepository repository;

    @MockitoBean
    NotificationClient notifications;

    @Test
    void retryDoesNotSendAnotherNotification() {
        long id = repository.saveAndFlush(DoorEvent.waitingAudio()).getId();
        try {
            service.complete(id);
            assertEquals(EventStatus.COMPLETED, statusOf(id));
            verify(notifications).sendAudioCompleted(id);

            service.complete(id);
            assertEquals(EventStatus.COMPLETED, statusOf(id));
            verifyNoMoreInteractions(notifications);
        } finally {
            repository.deleteById(id);
        }
    }

    private EventStatus statusOf(long id) {
        return repository.findById(id).orElseThrow().getStatus();
    }
}
```

테스트에 `@Transactional`을 붙이지 않아 서비스 호출마다 트랜잭션이 끝나도록 했습니다. 첫 호출 직후에 `verify`로 알림 한 건을 확인하고, 재시도 뒤에는 `verifyNoMoreInteractions`로 추가 호출이 없는지 확인합니다. 마지막에 총횟수만 세면 첫 요청에서 누락된 알림이 두 번째 요청에서 뒤늦게 전송되는 버그를 놓칠 수 있습니다.

## 다음에 확인할 것

표의 값은 순차 재시도의 예상 결과입니다. 다음에는 두 요청이 동시에 도착하도록 별도 트랜잭션을 열어 [비관적 락](2026-12-19-jpa-pessimistic-locking.md)을 얻은 두 번째 요청이 첫 번째 요청의 커밋 결과를 읽는지 확인합니다.

- [Spring 트랜잭션 이벤트](https://docs.spring.io/spring-framework/reference/data-access/transaction/event.html)
- [MockitoBean API](https://docs.spring.io/spring-framework/docs/6.2.x/javadoc-api/org/springframework/test/context/bean/override/mockito/MockitoBean.html)
- [Mockito 호출 검증](https://site.mockito.org/javadoc/current/org/mockito/Mockito.html)
