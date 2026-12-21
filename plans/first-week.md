# 첫 주 학습 계획과 기록

2026년 11월 30일부터 12월 6일까지 SQL과 네트워크를 복습하고, 12월 3일부터는 현관 이벤트 조회 API를 예로 Java 21과 Spring Boot를 공부했습니다.

| 계획일 | 복습할 질문 | 학습 기록 |
| --- | --- | --- |
| 11월 30일 | 커서가 마지막 행을 지나면 반복을 어떻게 끝낼까? | [SQL 커서와 종료 처리](../sql/2026-11-30-cursor-flow.md) |
| 12월 1일 | /26 네트워크의 주소 범위는 어떻게 계산할까? | [서브넷 계산과 Python 검산](../network/2026-12-01-subnet.md) |
| 12월 2일 | TCP와 UDP는 어떤 상황에서 각각 적합할까? | [TCP와 UDP 비교](../network/2026-12-02-tcp-udp.md) |
| 12월 3일 | 이벤트 조회 요청은 어떤 계층을 거쳐 DB에 도달할까? | [Controller, Service, Repository의 역할](../spring/2026-12-03-event-api-layers.md) |
| 12월 4일 | 엔티티에서 응답에 필요한 값만 어떻게 전달할까? | [Java record와 응답 DTO](../java/2026-12-04-record-response-dto.md) |
| 12월 5일 | 없는 이벤트를 조회하면 어떻게 404를 반환할까? | [12월 7일에 정리한 예외 처리](../spring/2026-12-07-event-not-found.md) |
| 12월 6일 | 이벤트 상태를 바꾸는 트랜잭션은 어디서 시작하고 끝낼까? | [JPA 변경 감지와 롤백](../spring/2026-12-06-jpa-transaction.md) |

## 이어서 확인할 내용

- MySQL에서 커서가 빈 결과를 만났을 때와 마지막 행을 읽었을 때의 동작을 비교합니다.
- 같은 이벤트 조회 API가 정상일 때와 조회에 실패했을 때의 응답을 [MockMvc 테스트 예제](../spring/2026-12-09-mockmvc-event-not-found.md)로 비교합니다.

[전체 학습 기록](../README.md)
