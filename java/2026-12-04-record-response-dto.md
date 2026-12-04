# 2026-12-04 · Java 21 record로 Spring Boot 응답 DTO 만들기

[어제 정리한 현관 이벤트 조회](../spring/2026-12-03-event-api-layers.md)에서는 Service가 조회 결과를 응답 DTO에 담았습니다. 오늘은 그 DTO를 Java 21의 `record`로 선언하고, 일반 클래스로 작성했을 때와 비교합니다.

## 응답에 필요한 필드 고르기

DTO(Data Transfer Object)는 데이터를 전달하기 위한 객체입니다. 학습 예제의 `GET /api/v1/events/42` 응답에는 앱에서 표시할 이벤트 번호와 상태만 담습니다.

```java
public record EventResponse(long id, String status) {
}
```

`id`와 `status`는 record 컴포넌트입니다. 이 선언만으로 두 값을 받는 생성자, 값을 읽는 `id()`와 `status()`, 컴포넌트에 기반한 `equals()`, `hashCode()`, `toString()`이 제공됩니다.

## 일반 클래스에서 줄어드는 코드

아래 클래스는 같은 두 값을 저장하고 조회하는 부분만 구현했습니다.

```java
public final class EventResponseClass {
    private final long id;
    private final String status;

    public EventResponseClass(long id, String status) {
        this.id = id;
        this.status = status;
    }

    public long getId() {
        return id;
    }

    public String getStatus() {
        return status;
    }
}
```

| 항목 | 위 일반 클래스 | EventResponse record |
| --- | --- | --- |
| 필드와 생성자 | 직접 선언 | 헤더의 컴포넌트로 생성 |
| 상태를 읽는 메서드 | `getStatus()` | `status()` |
| 값 기준 동등성 | `equals()`와 `hashCode()`를 별도로 구현해야 함 | 컴포넌트의 값을 기준으로 기본 구현 제공 |

## Service에서 DTO로 변환하기

어제 예제처럼 Service에서 조회한 이벤트의 두 값만 복사하면 됩니다. 이 예제에서는 `getStatus()`가 문자열을 반환한다고 가정합니다.

```java
DoorEvent event = eventRepository.findById(id)
        .orElseThrow(() -> new EventNotFoundException(id));
return new EventResponse(event.getId(), event.getStatus());
```

Controller가 `EventResponse`를 반환하면 Spring MVC는 설정된 메시지 변환기를 통해 응답 본문을 만듭니다. 기본 Jackson JSON 설정을 가정한 예상 응답입니다.

```json
{
  "id": 42,
  "status": "WAITING_AUDIO"
}
```

엔티티에 내부 메모 같은 필드가 추가되더라도, 이 DTO에 포함시키지 않으면 위 응답에는 나타나지 않습니다. 응답에 공개할 필드를 record 선언에서 바로 확인할 수 있습니다.

## 값이 바뀌는 객체를 담을 때

record 컴포넌트의 필드는 `final`입니다. 위 예제의 `long`과 `String`은 값 변경을 걱정할 필요가 없습니다. 변경 가능한 `List`를 컴포넌트로 받는 경우에는 원본 리스트의 변경이 DTO에서도 보일 수 있습니다. 목록의 구조를 고정해야 한다면 생성 시 `List.copyOf`를 사용할 수 있으며, 리스트 안의 요소가 변경 가능한 객체라면 요소의 변경은 따로 고려해야 합니다.

## 복습

- [ ] `EventResponse`의 상태를 읽는 Java 메서드 이름 적어 보기
- [ ] 응답에 새 필드를 추가할 때 record 선언과 Service 중 어디를 바꿔야 하는지 설명하기

## 참고 자료

- [Java SE 21 언어 명세 §8.10 Record Classes](https://docs.oracle.com/javase/specs/jls/se21/html/jls-8.html#jls-8.10)
- [Spring MVC의 @ResponseBody와 @RestController](https://docs.spring.io/spring-framework/reference/web/webmvc/mvc-controller/ann-methods/responsebody.html)
