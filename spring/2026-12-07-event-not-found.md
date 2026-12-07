# 2026-12-07 · Spring Boot에서 없는 이벤트를 404로 응답하기

[현관 이벤트 조회 예제](2026-12-03-event-api-layers.md)를 이어서, 존재하지 않는 ID를 요청했을 때 Service의 예외를 Spring MVC가 HTTP 응답으로 바꾸는 흐름을 정리합니다.

## Service에서 조회 실패 표현하기

`GET /api/v1/events/999`를 요청했고 DB에 999번 이벤트가 없다고 가정합니다. Repository의 `findById()`가 빈 `Optional`을 반환하면 Service는 `EventNotFoundException`을 던집니다. 예제에서는 예외 메시지에 이벤트 번호를 담습니다.

```java
final class EventNotFoundException extends RuntimeException {
    EventNotFoundException(long id) {
        super("이벤트 " + id + "번을 찾을 수 없습니다.");
    }
}

// EventService의 메서드
public EventResponse getEvent(long id) {
    DoorEvent event = eventRepository.findById(id)
            .orElseThrow(() -> new EventNotFoundException(id));
    return new EventResponse(event.getId(), event.getStatus());
}
```

예외 클래스와 Service 메서드를 발췌했습니다. 서비스의 필드, 엔티티, DTO 선언은 앞선 조회 예제와 같은 구성을 가정합니다.

## Spring MVC에서 HTTP 404로 바꾸기

`@RestControllerAdvice`에 예외 처리 메서드를 등록하면, 적용 범위 내 Controller 요청에서 해당 예외가 전달될 때 `@ExceptionHandler`가 처리합니다. `ResponseEntity`로 HTTP 상태와 응답 본문을 함께 정합니다.

```java
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;

@RestControllerAdvice
class EventExceptionHandler {
    @ExceptionHandler(EventNotFoundException.class)
    ResponseEntity<ErrorResponse> handleEventNotFound(EventNotFoundException ex) {
        return ResponseEntity.status(404)
                .body(new ErrorResponse("EVENT_NOT_FOUND", ex.getMessage()));
    }

    record ErrorResponse(String code, String message) {}
}
```

이 예제에서 성공 응답에는 이전 글의 `EventResponse`를, 실패 응답에는 별도의 `ErrorResponse` record를 사용합니다. 앱은 `code` 값으로 오류를 구분할 수 있습니다. 응답에 쓰는 메시지는 애플리케이션이 정의한 이 예외의 메시지로 한정합니다.

## 예상 응답

공식 문서를 토대로 구성한 학습 예제입니다. 아래는 기본 Spring MVC 타입 변환과 JSON 설정을 가정한 예상값입니다.

| 요청 | 조건 | 예상 상태 |
| --- | --- | --- |
| `GET /api/v1/events/42` | 42번 이벤트가 존재 | `200 OK` |
| `GET /api/v1/events/999` | 999번 이벤트가 없음 | `404 Not Found` |
| `GET /api/v1/events/abc` | 경로 변수를 `long`으로 변환할 수 없음 | `400 Bad Request` |

```json
{
  "code": "EVENT_NOT_FOUND",
  "message": "이벤트 999번을 찾을 수 없습니다."
}
```

## 복습

- [ ] `findById()`에서 조회 결과가 비었을 때, 어떤 메서드가 예외를 만들고 어떤 메서드가 HTTP 상태를 결정하는지 설명하기
- [ ] ID가 잘못된 요청과 ID는 맞지만 이벤트가 없는 요청의 상태 코드 구분하기

## 참고 자료

- [Spring MVC의 @ExceptionHandler](https://docs.spring.io/spring-framework/reference/web/webmvc/mvc-controller/ann-exceptionhandler.html)
- [Spring MVC의 @RestControllerAdvice](https://docs.spring.io/spring-framework/reference/web/webmvc/mvc-controller/ann-advice.html)
