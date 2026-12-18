# 2026-12-18 · Spring Data JPA에서 @Version으로 수정 충돌 감지하기

[복합 UNIQUE 제약 예제](2026-12-14-jpa-unique-constraint.md)에서는 같은 키의 행이 두 번 생성되는 상황을 다뤘습니다. 이번에는 이미 생성된 현관 이벤트 하나를 서로 다른 두 트랜잭션이 동시에 수정하는 상황을 살펴봅니다.

## 이벤트 상태가 덮어써지는 상황

이벤트 42번이 `WAITING_AUDIO`이고 버전이 3이라고 가정합니다. 음성 처리 요청과 만료 작업이 거의 동시에 같은 이벤트를 읽습니다.

| 순서 | 음성 처리 요청 A | 만료 작업 B |
| --- | --- | --- |
| 1 | 버전 3 조회 | 버전 3 조회 |
| 2 | `COMPLETED`로 바꾸고 커밋 | |
| 3 | | 조회 당시 상태를 기준으로 `EXPIRED`로 변경 시도 |

버전 확인 없이 상태를 저장하면 나중에 반영된 변경이 먼저 커밋된 결과를 덮어쓸 수 있습니다. 이 예제에서는 JPA의 낙관적 락으로 그 충돌을 감지합니다.

## 엔티티에 @Version 추가하기

```java
import jakarta.persistence.Version;

// DoorEvent 엔티티의 필드
@Version
private Long version;
```

JPA 구현체가 변경을 DB에 반영할 때 조회 당시 버전과 DB 버전을 비교합니다. 아래 SQL은 개념을 보여주는 예시입니다.

```sql
UPDATE door_event
SET status = 'COMPLETED', version = version + 1
WHERE id = 42 AND version = 3;
```

A가 먼저 커밋하면 DB의 버전은 4가 됩니다. B가 버전 3을 기준으로 쓰려 하면 충돌이 감지되고, JPA는 `OptimisticLockException`을 발생시키고 트랜잭션을 롤백 대상으로 표시합니다. 예외는 변경을 반영하는 flush 또는 커밋 시점에 드러날 수 있습니다.

## 충돌이 나면 최신 상태에서 판단하기

만료 작업이 충돌했다면 실패한 트랜잭션이 끝난 뒤 새 트랜잭션에서 이벤트를 다시 읽습니다. 최신 상태가 이미 `COMPLETED`라면 만료 처리를 건너뜁니다. 아직 만료 가능한 상태라면 현재 상태와 만료 시간을 다시 검증하고 처리합니다. 이전에 하려던 변경을 그대로 반복하면 최신 상태를 기준으로 한 업무 규칙을 놓칠 수 있습니다.

## 언제 어떤 방법을 쓸까?

| 상황 | 고려할 방법 |
| --- | --- |
| 동일한 키의 행이 여러 개 생기는 것을 막아야 함 | DB의 UNIQUE 제약 |
| 같은 행을 읽은 두 작업의 수정 충돌을 감지해야 함 | `@Version`을 이용한 낙관적 락 |
| 수정하기 전에 DB에서 다른 트랜잭션의 경쟁 접근을 제어해야 함 | `PESSIMISTIC_WRITE`를 이용한 비관적 락. 대기 시간과 트랜잭션 길이도 고려 |

낙관적 락을 실습할 때는 독립된 트랜잭션 둘이 같은 버전을 읽게 한 뒤 A를 먼저 커밋합니다. B의 저장이 실패하는지와, 별도 조회에서 A가 저장한 상태가 유지되는지를 함께 확인합니다. 이 글의 이벤트와 SQL은 학습용 예제입니다.

- [Jakarta Persistence 명세의 잠금과 동시성](https://jakarta.ee/specifications/persistence/3.2/jakarta-persistence-spec-3.2)
- [Spring Data JPA의 잠금 설정](https://docs.spring.io/spring-data/jpa/reference/jpa/locking.html)
