# 2026-12-03 · Spring Boot에서 현관 이벤트 조회 요청이 처리되는 흐름

현관 이벤트 하나를 조회하는 API를 예로, 요청이 HTTP에서 Java 코드와 DB를 거쳐 JSON 응답으로 돌아오는 과정을 정리합니다. 경로와 데이터는 학습용으로 구성했습니다.

## 세 계층의 역할

| 계층 | 담당하는 일 | 이 예제에서 하는 일 |
| --- | --- | --- |
| Controller | HTTP 요청을 받고 응답을 구성 | URL에서 이벤트 ID를 꺼내 Service를 호출 |
| Service | 유스케이스의 흐름과 업무 규칙을 처리 | 이벤트를 조회하고 응답 DTO에 필요한 값을 담음 |
| Repository | DB에 저장된 데이터에 접근 | 기본 키로 이벤트를 조회해 결과를 반환 |

## 이벤트 42번을 조회하면

1. 클라이언트가 `GET /api/v1/events/42`를 요청합니다.
2. Controller가 `@PathVariable`로 ID `42`를 받아 `getEvent(42L)`를 호출합니다.
3. Service가 Repository의 `findById(42L)`를 호출합니다. 이벤트가 있으면 응답 DTO를 만들고, 없으면 조회 실패를 나타내는 예외를 발생시킵니다.
4. 성공하면 Spring MVC가 응답 DTO를 JSON으로 변환해 반환합니다. 예외를 HTTP `404`로 연결하는 처리는 별도로 구성할 수 있습니다.

## Java 코드로 호출 관계 읽기

아래 코드는 핵심 메서드만 발췌한 학습 예제입니다. 생성자와 필드, 엔티티, 예외 클래스 정의는 생략했습니다.

```java
// @RestController가 붙은 클래스의 메서드
@GetMapping("/api/v1/events/{id}")
public EventResponse getEvent(@PathVariable("id") long id) {
    return eventService.getEvent(id);
}

// @Service가 붙은 클래스의 메서드
public EventResponse getEvent(long id) {
    DoorEvent event = eventRepository.findById(id)
            .orElseThrow(() -> new EventNotFoundException(id));
    return new EventResponse(event.getId(), event.getStatus());
}

interface DoorEventRepository extends JpaRepository<DoorEvent, Long> {
}

record EventResponse(long id, String status) {
}
```

이 예제에서는 `DoorEvent.getStatus()`가 문자열을 반환한다고 가정합니다. 이벤트가 존재할 때 예상하는 응답은 다음과 같습니다.

```json
{
  "id": 42,
  "status": "WAITING_AUDIO"
}
```

## 어떤 코드를 어디서 고치면 될까?

| 변경 사항 | 먼저 볼 곳 |
| --- | --- |
| URL을 바꾸거나 요청 파라미터를 추가 | Controller |
| 조회 결과에서 응답에 담을 항목을 변경 | Service와 응답 DTO |
| 이벤트 ID 대신 장치 ID와 상태로 검색 | Repository 조회 메서드와 이를 호출하는 Service |

## 다음 복습

- [ ] 이벤트가 없는 경우 Repository 결과가 Service에서 어떻게 처리되는지 설명하기
- [ ] 응답 DTO에 넣는 값 하나를 바꾸려면 어떤 코드를 수정할지 짚어 보기

## 참고 자료

- [Spring MVC의 @ResponseBody와 @RestController](https://docs.spring.io/spring-framework/reference/web/webmvc/mvc-controller/ann-methods/responsebody.html)
- [Spring Data JPA 공식 가이드](https://spring.io/guides/gs/accessing-data-jpa)
