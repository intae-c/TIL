# 2026-12-24 · Spring에서 커밋과 롤백에 따른 알림 호출 테스트하기

[이전 글](2026-12-21-transactional-event-listener.md)에서는 방문 이벤트의 음성 처리가 끝나면 `AudioCompleted`를 발행하고, DB 커밋 후에 알림을 보내도록 했습니다. 이벤트를 발행한 직후와 트랜잭션이 끝난 뒤에 각각 알림 호출 횟수를 확인해 봅니다.

## 무엇을 확인할까?

| 이벤트 42번을 발행한 위치 | 발행 직후 | 트랜잭션 종료 후 |
| --- | --- | --- |
| 커밋할 트랜잭션 안 | 0회 | 1회 |
| 롤백할 트랜잭션 안 | 0회 | 0회 |
| 트랜잭션 밖 | 0회 | 해당 없음 |

커밋 후에만 호출 횟수를 확인하면, 알림을 너무 일찍 보내는 코드도 테스트를 통과할 수 있습니다. 그래서 커밋 전에도 호출이 0회인지 검사합니다.

## Java 통합 테스트 예제

Spring Framework 6.2 이상을 사용하는 Spring Boot 프로젝트에서 이전 글의 동기식 리스너와 `TransactionTemplate` 빈을 사용합니다. 실제 알림 전송을 피하기 위해 `NotificationClient`를 목 객체로 교체합니다.

```java
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.transaction.support.TransactionTemplate;

import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;

@SpringBootTest
class AudioCompletedListenerTest {
    @Autowired
    TransactionTemplate transactions;

    @Autowired
    ApplicationEventPublisher events;

    @MockitoBean
    NotificationClient notifications;

    @Test
    void sendsOnceAfterCommit() {
        transactions.executeWithoutResult(status -> {
            events.publishEvent(new AudioCompleted(42L));
            verifyNoInteractions(notifications);
        });

        verify(notifications).sendAudioCompleted(42L);
    }

    @Test
    void skipsNotificationOnRollback() {
        transactions.executeWithoutResult(status -> {
            events.publishEvent(new AudioCompleted(42L));
            verifyNoInteractions(notifications);
            status.setRollbackOnly();
        });

        verifyNoInteractions(notifications);
    }

    @Test
    void skipsNotificationOutsideTransaction() {
        events.publishEvent(new AudioCompleted(42L));

        verifyNoInteractions(notifications);
    }
}
```

## 왜 테스트에 @Transactional을 붙이지 않았을까?

기본 설정에서 `TransactionTemplate`은 이미 진행 중인 트랜잭션이 있으면 거기에 참여합니다. 테스트 전체를 `@Transactional`로 감싸면 콜백이 끝나도 바깥 트랜잭션이 남아 있어 커밋 후 알림을 확인하기에는 이릅니다.

이 예제에서는 각 콜백이 끝날 때 커밋하거나, `setRollbackOnly()`로 표시했으면 롤백합니다. 마지막 테스트는 `fallbackExecution = false`인 기본 설정에서 트랜잭션 밖의 이벤트를 건너뛰는지 확인합니다.

표는 예제의 예상 결과입니다. 다음 실습에서는 서비스의 `complete(42L)`를 두 번 호출해 이미 완료된 방문 이벤트에 알림이 한 번만 전송되는지도 확인합니다.

- [Spring 트랜잭션 이벤트](https://docs.spring.io/spring-framework/reference/data-access/transaction/event.html)
- [TransactionTemplate 사용법](https://docs.spring.io/spring-framework/reference/data-access/transaction/programmatic.html)
- [MockitoBean API](https://docs.spring.io/spring-framework/docs/6.2.x/javadoc-api/org/springframework/test/context/bean/override/mockito/MockitoBean.html)
