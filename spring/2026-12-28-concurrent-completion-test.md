# 2026-12-28 · 완료 요청 두 건이 겹치면 잠금을 얻은 뒤 왜 상태를 다시 확인할까?

[지난 테스트](2026-12-27-idempotent-completion-test.md)에서는 첫 요청이 끝난 뒤 재시도했습니다. 이번에는 현관 기기의 음성 처리 완료 요청 A가 커밋되기 전에 B가 도착합니다. 두 요청이 모두 `WAITING_AUDIO`를 읽고 그 판단을 그대로 쓰면 최종 상태는 `COMPLETED`여도 알림이 두 번 갈 수 있습니다.

## Java 21로 두 요청의 순서 고정하기

`CyclicBarrier(2)`로 두 스레드가 모두 대기 상태를 읽을 때까지 기다립니다. 두 경우 모두 상태 변경은 `synchronized` 안에서 합니다. 차이는 **완료 여부를 판단할 때 어느 시점의 값을 쓰느냐**입니다. 반환값 `true` 한 번을 완료 이벤트 한 건으로 셉니다.

```java
import java.util.concurrent.*;

class CompletionRace {
    private boolean waiting = true;
    private final CyclicBarrier ready = new CyclicBarrier(2);

    boolean complete(boolean recheck) throws Exception {
        boolean snapshot = waiting;
        ready.await(5, TimeUnit.SECONDS);
        synchronized (this) {
            boolean shouldNotify = recheck ? waiting : snapshot;
            if (shouldNotify) {
                waiting = false;
            }
            return shouldNotify;
        }
    }

    static int countEvents(boolean recheck) throws Exception {
        var event = new CompletionRace();
        try (var pool = Executors.newFixedThreadPool(2)) {
            var a = pool.submit(() -> event.complete(recheck));
            var b = pool.submit(() -> event.complete(recheck));
            return (a.get() ? 1 : 0) + (b.get() ? 1 : 0);
        }
    }

    public static void main(String[] args) throws Exception {
        System.out.println("snapshot = " + countEvents(false));
        System.out.println("recheck = " + countEvents(true));
    }
}
```

`CompletionRace.java`로 저장하고 `java CompletionRace.java`를 실행한 결과입니다.

```text
snapshot = 2
recheck = 1
```

두 방식을 각각 100회 반복해도 매번 같은 결과가 나왔습니다. 첫 번째 스레드가 `waiting`을 `false`로 바꿔도 두 번째 스레드의 지역 변수 `snapshot`에는 `true`가 남습니다. 잠금을 얻은 뒤 공유 필드를 다시 읽으면 두 번째 스레드는 완료 처리를 건너뜁니다.

## Spring에서 실제 잠금 대기 확인하기

여러 서버가 같은 DB를 쓰면 각 JVM의 객체 잠금은 서로 독립적입니다. [완료 서비스](2026-12-21-transactional-event-listener.md)는 [비관적 쓰기 락](2026-12-19-jpa-pessimistic-locking.md)으로 행을 조회한 뒤 상태를 확인합니다.

아래 코드는 지난 글의 `DoorEventCompletionTest`에 추가하는 예제입니다. MySQL 8.4 InnoDB 테스트 DB에서 JPA와 JDBC가 같은 데이터 소스를 사용하고, 커넥션 두 개 이상과 `performance_schema.data_lock_waits` 조회 권한이 필요합니다. 테스트 메서드에는 `@Transactional`을 붙이지 않습니다.

```java
// 추가 import
import java.time.Duration;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.transaction.support.TransactionTemplate;
import static org.awaitility.Awaitility.await;

// DoorEventCompletionTest 내부
@Autowired TransactionTemplate tx;
@Autowired JdbcTemplate jdbc;

@Test
void overlappingRequestsNotifyOnce() throws Exception {
    long id = repository.saveAndFlush(DoorEvent.waitingAudio()).getId();
    try (var worker = Executors.newSingleThreadExecutor()) {
        Future<?> second = tx.execute(status -> {
            service.complete(id); // A는 바깥 트랜잭션에 참여해 잠금을 유지한다.
            var request = worker.submit(() -> service.complete(id));

            await().pollInSameThread().atMost(Duration.ofSeconds(5))
                    .until(() -> jdbc.queryForObject("""
                            SELECT COUNT(*)
                            FROM performance_schema.data_lock_waits
                            WHERE BLOCKING_THREAD_ID = PS_CURRENT_THREAD_ID()
                            """, Integer.class) > 0);
            return request;
        }); // A 커밋 후 B가 잠금을 얻을 수 있다.

        second.get(5, TimeUnit.SECONDS);
        assertEquals(EventStatus.COMPLETED, statusOf(id));
        verify(notifications).sendAudioCompleted(id);
        verifyNoMoreInteractions(notifications);
    } finally {
        repository.deleteById(id);
    }
}
```

`pollInSameThread()`로 A의 트랜잭션에 연결된 DB 세션에서 대기 관계를 조회합니다. 다른 작업이 접근하지 않는 테스트 전용 행을 사용합니다. A가 잠금을 쥔 채 `second.get()`을 호출하면 B는 A의 커밋을, A는 B의 종료를 기다리므로 결과는 커밋 뒤에 받습니다.

**Spring 테스트의 예상 결과**는 B가 잠금 대기 후 `COMPLETED`를 읽고, 두 요청이 모두 끝났을 때 알림 클라이언트 호출이 한 번인 것입니다. 이번에 실행한 범위는 Java 21 실험입니다. 다음에는 A가 롤백되면 B가 완료 처리를 이어받는 경우를 살펴봅니다.

## 참고 자료

- [Java 21 CyclicBarrier](https://docs.oracle.com/en/java/javase/21/docs/api/java.base/java/util/concurrent/CyclicBarrier.html)
- [Spring 트랜잭션 전파](https://docs.spring.io/spring-framework/reference/data-access/transaction/declarative/tx-propagation.html)
- [MySQL 잠금 읽기](https://dev.mysql.com/doc/refman/8.4/en/innodb-locking-reads.html) · [잠금 대기 테이블](https://dev.mysql.com/doc/refman/8.4/en/performance-schema-data-lock-waits-table.html)
