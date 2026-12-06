# 2026-12-06 · Spring Data JPA로 현관 이벤트 상태 변경하기

[현관 이벤트 조회 예제](2026-12-03-event-api-layers.md)를 이어서, 이벤트를 변경하는 상황을 살펴봅니다. 이벤트 42번을 `WAITING_AUDIO`에서 `COMPLETED`로 바꾸고 변경 이력을 남기는 학습용 예제입니다.

## 트랜잭션의 범위를 Service에 두기

이 작업에서는 **이벤트 상태 변경과 변경 이력 저장이 함께 성공해야** 합니다. 같은 DB를 사용하는 두 Repository 호출을 하나의 Service 메서드 안에 두고 Spring의 `@Transactional`을 붙입니다.

```java
// @Service가 붙은 클래스에 들어가는 메서드 예제
// import org.springframework.transaction.annotation.Transactional;
@Transactional
public void completeEvent(long id) {
    DoorEvent event = eventRepository.findById(id)
            .orElseThrow(() -> new EventNotFoundException(id));

    EventStatus previousStatus = event.getStatus();
    event.complete();

    historyRepository.save(
            new EventStatusHistory(id, previousStatus, event.getStatus()));
}
```

`event.complete()`는 현재 상태에서 완료로 전환할 수 있는지 확인하고 상태를 바꾸는 도메인 메서드라고 가정합니다. 이 코드는 흐름에 집중하기 위해 클래스 정의를 생략했습니다.

## 이벤트를 save하지 않아도 UPDATE가 나가는 이유

1. Service 메서드를 Spring이 관리하는 빈을 통해 호출하면 트랜잭션 안에서 조회가 시작됩니다.
2. `findById()`가 반환한 이벤트는 현재 영속성 컨텍스트가 관리하는 엔티티입니다.
3. `event.complete()`가 필드를 바꾸면 JPA가 동기화(flush)할 때 변경을 감지해 UPDATE를 반영합니다. 이 동작을 변경 감지(dirty checking)라고 합니다.
4. 트랜잭션이 정상 커밋되면 상태와 이력이 함께 저장됩니다. SQL이 flush에서 실행된 순간과 트랜잭션이 커밋되는 순간은 구분합니다.

위 코드는 **같은 트랜잭션 안에서 조회한 관리 상태 엔티티**에 한해 `eventRepository.save(event)`를 생략했습니다. 새 이력은 Repository의 `save()`로 저장합니다.

## 성공과 실패를 확인하는 방법

| 조건 | 이벤트 상태 | 변경 이력 |
| --- | --- | --- |
| 상태 변경과 이력 저장이 모두 성공 | `COMPLETED` | 1건 추가 |
| 이력 저장 중 런타임 예외가 트랜잭션 밖으로 전달 | 기존 `WAITING_AUDIO` 유지 | 추가 없음 |

위 표는 같은 트랜잭션과 기본 롤백 규칙을 가정한 예상 결과입니다. Spring의 기본 규칙은 검사 예외(checked exception)를 던졌을 때 자동으로 롤백하지 않습니다. 해당 예외에서도 롤백해야 하는 작업이라면 `@Transactional(rollbackFor = 특정예외.class)`처럼 규칙을 명시할 수 있습니다.

실습에서는 요청이 끝난 뒤 별도 조회로 DB의 최신 상태와 이력 건수를 함께 확인합니다. 이 기록은 개념 예제이며 표의 결과는 실습에서 확인할 기대값입니다.

## 복습

- [ ] 상태 변경과 이력 저장의 트랜잭션을 따로 열면 어떤 문제가 생길지 설명하기
- [ ] JPA의 flush와 DB의 commit을 구분해 설명하기

## 참고 자료

- [Spring Data JPA의 트랜잭션 범위](https://docs.spring.io/spring-data/jpa/reference/jpa/transactions.html)
- [Spring의 기본 롤백 규칙](https://docs.spring.io/spring-framework/reference/data-access/transaction/declarative/rolling-back.html)
