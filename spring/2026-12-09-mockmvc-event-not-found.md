# 2026-12-09 · MockMvc로 이벤트 조회 API의 404 응답 테스트하기

[현관 이벤트의 404 예외 처리](2026-12-07-event-not-found.md)를 이어서, 같은 엔드포인트가 정상 조회와 조회 실패에 서로 다른 응답을 보내는지 확인하는 테스트를 작성합니다.

## 확인할 응답

| 요청 | Service가 하도록 설정할 동작 | 검증할 응답 |
| --- | --- | --- |
| `GET /api/v1/events/42` | 이벤트 DTO 반환 | `200 OK`, JSON의 `id`와 `status` |
| `GET /api/v1/events/999` | `EventNotFoundException` 발생 | `404 Not Found`, JSON의 `code`가 `EVENT_NOT_FOUND` |

## 테스트 코드

Spring MVC 프로젝트에 `spring-boot-starter-test`가 추가되어 있고, 앞선 예제의 Controller, Service, 응답 DTO, 예외와 Advice를 같은 패키지에서 사용할 수 있다고 가정합니다. Controller에는 Service를 받는 생성자가 있다고 가정합니다.

```java
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.http.MediaType;
import org.springframework.test.web.servlet.MockMvc;

import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;
import static org.springframework.test.web.servlet.setup.MockMvcBuilders.standaloneSetup;

class EventControllerTest {
    private EventService service;
    private MockMvc mvc;

    @BeforeEach
    void setUp() {
        service = mock(EventService.class);
        mvc = standaloneSetup(new EventController(service))
                .setControllerAdvice(new EventExceptionHandler())
                .build();
    }

    @Test
    void returnsExistingEvent() throws Exception {
        when(service.getEvent(42L))
                .thenReturn(new EventResponse(42L, "WAITING_AUDIO"));

        mvc.perform(get("/api/v1/events/{id}", 42L))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.id").value(42))
                .andExpect(jsonPath("$.status").value("WAITING_AUDIO"));
    }

    @Test
    void returnsStructuredErrorForMissingEvent() throws Exception {
        when(service.getEvent(999L))
                .thenThrow(new EventNotFoundException(999L));

        mvc.perform(get("/api/v1/events/{id}", 999L))
                .andExpect(status().isNotFound())
                .andExpect(content().contentTypeCompatibleWith(MediaType.APPLICATION_JSON))
                .andExpect(jsonPath("$.code").value("EVENT_NOT_FOUND"));
    }
}
```

## 테스트 범위

`standaloneSetup`으로 Controller를 직접 연결하고 `setControllerAdvice`로 앞선 예외 처리기를 등록합니다. 요청 매핑부터 예외 처리와 응답 변환까지 테스트 대상에 들어갑니다. Service는 목 객체라서 DB 조회나 운영 환경의 Spring Security 설정은 별도 테스트가 필요합니다.

`isNotFound()`는 HTTP 상태를 확인하고, `jsonPath("$.code")`는 앱이 분기 처리할 오류 코드를 확인합니다. 예제의 두 결과는 실행 시 확인할 기대값입니다.

## 참고 자료

- [Spring MockMvc 설정 방식](https://docs.spring.io/spring-framework/reference/6.2/testing/mockmvc/setup-options.html)
- [Spring MockMvc 응답 검증](https://docs.spring.io/spring-framework/reference/testing/mockmvc/hamcrest/expectations.html)
