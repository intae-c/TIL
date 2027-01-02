# TIL — Today I Learned

Java 21과 Spring Boot를 공부하며 API 설계, 테스트, 데이터 처리에 관해 정리한 기록입니다. [DataCat의 무인현관 서버](https://github.com/centreject/DataCat/tree/main/server)에서 다룬 방문 이벤트를 학습용 예제로 단순화해, 조회 요청부터 녹음 처리와 알림 전송까지 살펴봅니다.

## Java와 Spring Boot

### API 설계와 테스트

| 날짜 | 주제 | 학습 기록 |
| --- | --- | --- |
| 2026-12-03 | 계층별 역할 | [이벤트 조회 요청이 Controller에서 Repository까지 어떻게 전달될까?](spring/2026-12-03-event-api-layers.md) |
| 2026-12-04 | Java record | [엔티티에서 응답에 필요한 값만 어떻게 꺼낼까?](java/2026-12-04-record-response-dto.md) |
| 2026-12-07 | 예외 처리 | [없는 이벤트를 조회하면 어떻게 404를 반환할까?](spring/2026-12-07-event-not-found.md) |
| 2026-12-09 | MockMvc | [조회 성공과 실패의 HTTP 상태와 JSON 응답을 어떻게 검증할까?](spring/2026-12-09-mockmvc-event-not-found.md) |
| 2026-12-10 | Mockito | [같은 녹음을 다시 받아도 분석과 알림이 반복되지 않는지 어떻게 확인할까?](spring/2026-12-10-audio-deduplication-test.md) |

### JPA와 트랜잭션

| 날짜 | 주제 | 학습 기록 |
| --- | --- | --- |
| 2026-12-06 | 변경 감지와 롤백 | [이벤트 상태를 바꾸는 트랜잭션의 범위는 어디까지일까?](spring/2026-12-06-jpa-transaction.md) |
| 2026-12-14 | 복합 UNIQUE 제약 | [두 요청이 동시에 들어오면 중복 저장을 어떻게 막을까?](spring/2026-12-14-jpa-unique-constraint.md) |
| 2026-12-18 | 낙관적 락 | [@Version은 수정 충돌을 어떻게 감지할까?](spring/2026-12-18-jpa-optimistic-locking.md) |
| 2026-12-19 | 비관적 락 | [음성 처리와 만료 작업이 같은 이벤트를 수정하면 어떻게 될까?](spring/2026-12-19-jpa-pessimistic-locking.md) |
| 2026-12-21 | 트랜잭션 이벤트 | [DB 커밋이 성공했을 때만 완료 알림을 보내려면?](spring/2026-12-21-transactional-event-listener.md) |
| 2026-12-24 | 트랜잭션 이벤트 테스트 | [커밋과 롤백에 따라 알림 호출 횟수가 달라지는지 어떻게 검증할까?](spring/2026-12-24-transactional-event-test.md) |
| 2026-12-27 | 멱등성 테스트 | [같은 완료 요청을 두 번 보내도 알림은 한 번만 갈까?](spring/2026-12-27-idempotent-completion-test.md) |
| 2026-12-28 | 동시성 테스트 | [완료 요청 두 건이 겹치면 잠금을 얻은 뒤 왜 상태를 다시 확인할까?](spring/2026-12-28-concurrent-completion-test.md) |
| 2026-12-30 | 롤백과 동시성 | [먼저 온 요청이 롤백되면 누가 완료 알림을 보낼까?](spring/2026-12-30-rollback-handoff-test.md) |
| 2026-12-31 | 트랜잭셔널 아웃박스 | [DB 커밋 직후 알림 전송이 실패하면 어떻게 다시 보낼까?](spring/2026-12-31-transactional-outbox.md) |
| 2027-01-02 | 아웃박스 작업 선점 | [두 작업자가 같은 알림을 읽으면 누가 발송할까?](spring/2027-01-02-outbox-worker-claim.md) |
| 2027-01-03 | 아웃박스 재시도 정책 | [실패한 알림은 언제 다시 보내고 언제 멈출까?](spring/2027-01-03-outbox-retry-policy.md) |

## SQL과 네트워크

| 날짜 | 주제 | 학습 기록 |
| --- | --- | --- |
| 2026-11-29 | SQL 커서와 복합 정렬 | [급여 상위 3명 조회](sql/2026-11-29-cursor.md) · [SQL 예제](sql/emp_salrank.sql) |
| 2026-11-30 | 커서 종료 처리 | [OPEN, FETCH, NOT FOUND의 동작 순서](sql/2026-11-30-cursor-flow.md) |
| 2026-12-01 | IPv4 서브넷 | [/26 주소 범위 계산과 Python 검산](network/2026-12-01-subnet.md) |
| 2026-12-02 | TCP와 UDP | [전송 방식의 차이와 사용 예시](network/2026-12-02-tcp-udp.md) |

## 기록 방법

하나의 질문에서 시작해 예제와 동작 이유를 정리합니다. 직접 확인한 결과와 다음 실습에서 확인할 예상 결과를 구분합니다.

[학습 기록 양식](templates/daily.md) · [첫 주 학습 계획과 기록](plans/first-week.md)
