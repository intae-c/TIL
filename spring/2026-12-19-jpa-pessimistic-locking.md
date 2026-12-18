# 2026-12-19 · Spring Data JPA의 비관적 쓰기 락으로 이벤트 상태 변경하기

[어제의 낙관적 락 예제](2026-12-18-jpa-optimistic-locking.md)에서는 음성 처리 요청과 만료 작업이 같은 이벤트를 수정하다가 버전 충돌을 만났습니다. 오늘은 두 작업이 같은 이벤트에 대한 잠금을 얻은 뒤 상태를 판단하도록 바꿔 봅니다.

## Repository에서 잠금을 걸고 조회하기

```java
import jakarta.persistence.LockModeType;
import java.util.Optional;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

interface DoorEventRepository extends JpaRepository<DoorEvent, Long> {
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select e from DoorEvent e where e.id = :id")
    Optional<DoorEvent> findByIdForUpdate(@Param("id") long id);
}
```

잘못된 상태 전이를 피하려면 음성 완료 요청과 만료 작업이 둘 다 이 조회를 사용하고, 잠금을 얻은 이후에 최신 상태와 변경 조건을 확인해야 합니다.

## Service에서 조회와 수정을 한 트랜잭션으로 묶기

```java
import org.springframework.transaction.annotation.Transactional;

// EventService의 메서드 예제
@Transactional
public void complete(long eventId) {
    DoorEvent event = repository.findByIdForUpdate(eventId)
            .orElseThrow(() -> new EventNotFoundException(eventId));

    if (event.isWaitingAudio()) {
        event.complete();
    }
}
```

Spring에서 관리하는 Service를 트랜잭션 프록시를 통해 호출하는 예제입니다. 잠근 행의 상태를 확인하고 관리 상태 엔티티를 수정한 뒤, 커밋 또는 롤백으로 트랜잭션이 끝날 때 잠금이 풀립니다.

| 순서 | 음성 완료 요청 A | 만료 작업 B |
| --- | --- | --- |
| 1 | 이벤트 42번 잠금 획득 | |
| 2 | `WAITING_AUDIO`를 `COMPLETED`로 변경 | 같은 행의 잠금이 풀리기를 기다림 |
| 3 | 커밋 | 대기 중 타임아웃 없이 잠금을 얻으면 최신 상태를 확인하고 만료 처리 생략 |

## 운영에서 고려할 점

- 잠금을 가진 트랜잭션 안에서는 필요한 DB 작업만 짧게 처리합니다. 음성 분석이나 알림 API처럼 시간이 오래 걸리는 호출은 잠금 범위 밖으로 옮기는 방안을 검토합니다.
- 잠금 대기가 길어지면 DB나 설정에 따라 요청이 실패할 수 있습니다. 여러 행을 잠그는 작업은 같은 순서로 접근하는 방식을 고려합니다.
- `@Version`은 변경 시점에 버전을 비교해 충돌을 감지합니다. `PESSIMISTIC_WRITE`는 상태를 판단하기 전에 잠금을 얻으므로 경쟁 요청에 대기 비용이 생깁니다.

위 코드는 학습용 예제입니다. 실습할 때는 같은 DB의 독립된 두 트랜잭션으로 잠금 대기와 커밋 이후 상태를 확인합니다.

- [Spring Data JPA의 잠금 설정](https://docs.spring.io/spring-data/jpa/reference/jpa/locking.html)
- [Jakarta Persistence 명세의 잠금과 동시성](https://jakarta.ee/specifications/persistence/3.2/jakarta-persistence-spec-3.2)
