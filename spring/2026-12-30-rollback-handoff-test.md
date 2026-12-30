# 2026-12-30 · 먼저 온 요청이 롤백되면 누가 완료 알림을 보낼까?

[지난 글](2026-12-28-concurrent-completion-test.md)에서는 현관 기기의 음성 처리 완료 요청 A가 행을 잠그고, 같은 요청 B가 기다렸습니다. 이번에는 A가 상태를 변경하고 이벤트까지 발행한 뒤 롤백되는 상황을 살펴봅니다.

[완료 서비스](2026-12-21-transactional-event-listener.md)는 잠금을 얻은 뒤 `WAITING_AUDIO`일 때만 상태를 바꿉니다. A가 롤백하면 변경이 취소되고 A의 `AFTER_COMMIT` 리스너는 실행되지 않습니다. 잠금을 얻은 B가 대기 상태를 읽고 처리를 마치면 B의 커밋 후에 알림이 나갑니다.

| A의 결과 | B가 잠금을 얻고 읽을 상태 | B의 동작 | 예상 알림 호출 |
| --- | --- | --- | --- |
| 커밋 | `COMPLETED` | 완료 처리 생략 | A에서 1회 |
| 롤백 | `WAITING_AUDIO` | 완료 처리 후 커밋 | B에서 1회 |

두 경우 모두 최종 상태는 `COMPLETED`이고 알림은 한 번입니다. **롤백한 A가 잘못 알리고 B가 알림을 누락해도 총횟수 검증은 통과합니다.**

## Spring Boot에서 알림을 보낸 요청까지 검증하기

[기존 테스트 클래스](2026-12-27-idempotent-completion-test.md)에 12월 28일 예제의 `tx`, `jdbc` 필드와 import를 그대로 사용합니다. MySQL 8.4 InnoDB 테스트 DB에 전용 행을 만들고 커넥션 두 개 이상을 사용합니다. 테스트 전체를 트랜잭션으로 감싸지 않습니다.

```java
import java.util.concurrent.atomic.AtomicReference;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;
import static org.junit.jupiter.api.Assertions.assertSame;
import static org.mockito.Mockito.doAnswer;
import static org.mockito.Mockito.verifyNoInteractions;

// DoorEventCompletionTest 내부
@ParameterizedTest
@ValueSource(booleans = {false, true})
void onlyCommittedRequestNotifies(boolean rollbackA) throws Exception {
    long id = repository.saveAndFlush(DoorEvent.waitingAudio()).getId();
    Thread a = Thread.currentThread();
    var sender = new AtomicReference<Thread>();

    try (var worker = Executors.newSingleThreadExecutor()) {
        doAnswer(call -> {
            sender.set(Thread.currentThread());
            return null;
        }).when(notifications).sendAudioCompleted(id);

        Future<Thread> second = tx.execute(status -> {
            service.complete(id);
            repository.flush();

            var request = worker.submit(() -> {
                service.complete(id);
                return Thread.currentThread();
            });

            await().pollInSameThread().atMost(Duration.ofSeconds(5))
                    .until(() -> jdbc.queryForObject("""
                            SELECT COUNT(*)
                            FROM performance_schema.data_lock_waits
                            WHERE BLOCKING_THREAD_ID = PS_CURRENT_THREAD_ID()
                            """, Integer.class) > 0);
            verifyNoInteractions(notifications);
            if (rollbackA) {
                status.setRollbackOnly();
            }
            return request;
        });

        Thread b = second.get(5, TimeUnit.SECONDS);
        assertEquals(EventStatus.COMPLETED, statusOf(id));
        verify(notifications).sendAudioCompleted(id);
        verifyNoMoreInteractions(notifications);
        assertSame(rollbackA ? b : a, sender.get());
    } finally {
        repository.deleteById(id);
    }
}
```

`flush()`로 A의 UPDATE를 DB에 보낸 뒤에도 트랜잭션은 열려 있습니다. B의 잠금 대기를 확인하고 콜백을 끝내야 A의 커밋 또는 롤백으로 잠금이 풀립니다. 그 뒤에 `second.get()`으로 B의 종료를 기다립니다.

위 코드는 동기식 리스너를 전제로 한 통합 테스트 예제입니다. 비동기 리스너라면 이벤트에 요청 식별자를 담아 호출 주체를 구분할 수 있습니다.

## 두 DB 연결로 확인한 결과

SQLite 3.55.0에서 각 실험을 `WAITING_AUDIO`로 시작했습니다. A가 트랜잭션 안에서 아래 SQL을 실행한 뒤 B도 같은 SQL을 실행했습니다. 대기 시간을 0으로 설정한 B는 두 경우 모두 `SQLITE_BUSY`를 받았습니다. A의 트랜잭션을 끝낸 뒤 B에서 다시 실행했습니다.

```sql
UPDATE door_event SET status = 'COMPLETED'
WHERE id = 42 AND status = 'WAITING_AUDIO';
```

| A의 종료 방식 | B가 재시도 직전에 읽은 상태 | B가 변경한 행 수 | 최종 상태 |
| --- | --- | --- | --- |
| COMMIT | COMPLETED | 0 | COMPLETED |
| ROLLBACK | WAITING_AUDIO | 1 | COMPLETED |

직접 확인한 범위는 SQLite의 조건부 갱신입니다. 위 Spring·MySQL 예제의 잠금 대기와 알림 호출은 예상 결과입니다. 다음에는 DB 커밋 직후 알림 전송이 실패했을 때 발송할 작업을 남기는 방법을 살펴봅니다.

## 참고 자료

- [Spring 트랜잭션 이벤트](https://docs.spring.io/spring-framework/reference/data-access/transaction/event.html) · [TransactionTemplate과 롤백](https://docs.spring.io/spring-framework/reference/data-access/transaction/programmatic.html)
- [MySQL 잠금 읽기](https://dev.mysql.com/doc/refman/8.4/en/innodb-locking-reads.html) · [SQLite 트랜잭션](https://www.sqlite.org/lang_transaction.html)
