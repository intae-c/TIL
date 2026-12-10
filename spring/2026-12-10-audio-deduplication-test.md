# 2026-12-10 · Mockito로 녹음 중복 처리 방지 테스트하기

[지난 MockMvc 예제](2026-12-09-mockmvc-event-not-found.md)에서는 HTTP 응답을 검증했습니다. 이번에는 DataCat의 녹음 재전송 상황에서 아이디어를 가져와, 같은 방문 이벤트에 같은 녹음이 다시 들어왔을 때 Service가 무엇을 호출하는지 Mockito로 검증합니다. 코드와 입력은 학습용 예제입니다.

## 무엇을 중복으로 볼까?

동일한 이벤트 ID와 동일한 SHA-256 해시로 저장한 분석 결과가 있으면 기존 결과를 돌려줍니다. 같은 파일이 다른 방문 이벤트에 들어온 경우도 구분하려고 조회 조건에 이벤트 ID를 포함했습니다. 이 예제에서 해시 비교는 파일의 바이트가 같은지를 다룹니다.

| 상황 | Service 동작 | 테스트에서 확인할 것 |
| --- | --- | --- |
| 기존 결과 있음 | 저장된 분석 결과 반환 | 분석기와 알림 전송기를 호출하지 않음 |
| 기존 결과 없음 | 분석하고 결과를 저장한 뒤 알림 전송 | 새 결과를 반환하고 세 작업을 각각 한 번 호출 |

## Service의 핵심 분기

```java
AudioResult process(long eventId, byte[] audio) {
    String sha256 = sha256Hex(audio);
    return results.findByEventIdAndSha256(eventId, sha256)
            .orElseGet(() -> {
                AudioResult result = analyzer.analyze(audio);
                results.save(eventId, sha256, result);
                notifications.send(eventId, result);
                return result;
            });
}
```

`sha256Hex`는 파일 바이트의 SHA-256을 16진수로 계산하는 메서드라고 가정합니다. `orElseGet`에 넣은 동작은 조회 결과가 비어 있을 때 실행됩니다.

## 재전송을 테스트하기

아래는 JUnit 5와 Mockito를 사용하는 테스트 메서드 예제입니다. `service`에 `results`, `analyzer`, `notifications` 목 객체를 주입했다고 가정합니다.

```java
@Test
void reusesTheSavedResultWithoutAnalyzingOrNotifying() {
    long eventId = 42L;
    byte[] audio = {1, 2, 3};
    String sha256 = "039058c6f2c0cb492c533b0a4d14ef77cc0f78abccced5287d84a1a2011cfb81";
    AudioResult saved = new AudioResult("DELIVERY");

    when(results.findByEventIdAndSha256(eventId, sha256))
            .thenReturn(Optional.of(saved));

    AudioResult actual = service.process(eventId, audio);

    assertEquals(saved, actual);
    verifyNoInteractions(analyzer, notifications);
    verify(results, never()).save(eq(eventId), anyString(), any(AudioResult.class));
}
```

`assertEquals`는 기존 결과를 재사용했는지 확인합니다. `verifyNoInteractions`는 분석기와 알림 전송기에 호출이 한 번도 없었는지 확인합니다. `never()`는 해당 이벤트의 결과를 다시 저장하는 호출이 없었는지 확인합니다.

이 테스트는 기존 결과가 이미 저장된 상태에서의 재전송을 다룹니다. 두 요청이 동시에 들어와 둘 다 조회에 실패하는 경우는 별도입니다. DB에서 중복 행을 막는 제약과 분석·알림이 두 번 실행되지 않도록 처리하는 방법을 각각 검증해야 합니다.

- [Mockito의 호출 검증 API](https://javadoc.io/static/org.mockito/mockito-core/5.22.0/org.mockito/org/mockito/Mockito.html)
