# TIL — Today I Learned

SQL, Spring Boot, 네트워크를 공부하며 이해한 내용과 문제 해결 과정을 기록합니다.

## 하루 10분 기록 방법

1. 오늘 공부하거나 수정한 것 중 하나를 고릅니다.
2. [매일 기록 양식](templates/daily.md)을 복사해 `주제/YYYY-MM-DD-제목.md` 파일을 만듭니다.
3. 배운 점, 코드나 예시, 다음에 확인할 내용을 적습니다.
4. 개인 저장소의 기본 브랜치인 `main`에 커밋합니다.

주제가 떠오르지 않으면 [첫 7일 기록 계획](plans/first-week.md)에서 고릅니다. 계획보다 실제로 공부한 내용을 우선합니다.

## 학습 기록

| 날짜 | 주제 | 기록 |
| --- | --- | --- |
| 2026-11-29 | SQL 커서와 복합 정렬 | [급여 상위 3명 조회](sql/2026-11-29-cursor.md) |
| 2026-11-30 | SQL 커서 흐름과 종료 처리 | [OPEN·FETCH·NOT FOUND 복습](sql/2026-11-30-cursor-flow.md) |
| 2026-12-01 | IPv4 서브넷 계산 | [/26 계산 예제와 Python 검산](network/2026-12-01-subnet.md) |
| 2026-12-02 | TCP와 UDP 비교 | [차이 3가지와 사용 예시](network/2026-12-02-tcp-udp.md) |
| 2026-12-03 | Spring Boot API의 계층별 역할 | [현관 이벤트 조회 흐름](spring/2026-12-03-event-api-layers.md) |
| 2026-12-04 | Java 21 record와 응답 DTO | [현관 이벤트 응답 DTO 예제](java/2026-12-04-record-response-dto.md) |
| 2026-12-06 | Spring Data JPA와 트랜잭션 | [현관 이벤트 상태 변경 예제](spring/2026-12-06-jpa-transaction.md) |
| 2026-12-07 | Spring Boot API 예외 처리 | [없는 이벤트를 404로 응답하기](spring/2026-12-07-event-not-found.md) |
| 2026-12-09 | Spring Boot MockMvc 테스트 | [이벤트 조회 API의 200·404 응답 검증](spring/2026-12-09-mockmvc-event-not-found.md) |
| 2026-12-10 | Mockito로 녹음 중복 처리 검증 | [재분석과 중복 알림 방지 테스트](spring/2026-12-10-audio-deduplication-test.md) |
| 2026-12-14 | JPA 복합 UNIQUE 제약 | [동시 요청의 중복 저장 방지](spring/2026-12-14-jpa-unique-constraint.md) |
| 2026-12-18 | Spring Data JPA 낙관적 락 | [@Version으로 수정 충돌 감지하기](spring/2026-12-18-jpa-optimistic-locking.md) |
| 2026-12-19 | Spring Data JPA 비관적 락 | [PESSIMISTIC_WRITE로 이벤트 상태 변경하기](spring/2026-12-19-jpa-pessimistic-locking.md) |
| 2026-12-21 | Spring 트랜잭션 이벤트 | [커밋 이후에만 완료 알림 보내기](spring/2026-12-21-transactional-event-listener.md) |

## 파일 이름 예시

| 주제 | 파일 이름 예시 |
| --- | --- |
| SQL | `sql/2026-11-30-group-by.md` |
| 네트워크 | `network/2026-12-01-subnet.md` |
| Spring Boot | `spring/2026-12-02-controller-service.md` |
| 문제 해결 | `troubleshooting/2026-12-03-db-connection.md` |

폴더는 해당 주제의 첫 기록을 추가할 때 만들면 됩니다.

## GitHub 화면에서 바로 기록하기

1. 저장소에서 **Add file → Create new file**을 누릅니다.
2. 파일 이름에 폴더와 날짜를 함께 적습니다.
3. 내용을 작성하고 **Commit changes**를 누릅니다.
4. 커밋 메시지를 적고 **Commit directly to the main branch**를 선택합니다.

예시 메시지: `docs: SQL GROUP BY와 HAVING 차이 정리`

## 컴퓨터에서 작업할 때

원하는 작업 폴더에서 저장소를 한 번 복제합니다.

```powershell
git clone https://github.com/intae-c/TIL.git
Set-Location TIL
```

Git 작성자 이메일은 GitHub Settings → Emails에 등록된 이메일 또는 거기에 표시된 본인의 noreply 주소와 같아야 합니다.

기록 파일을 저장한 뒤 실제로 변경한 파일을 지정해 올립니다.

```powershell
git pull --ff-only
git status
git add -- sql/2026-11-30-group-by.md
git commit -m "docs: SQL GROUP BY와 HAVING 차이 정리"
git push origin main
```

위 파일 이름은 예시입니다. 실제 작성한 파일 이름을 사용합니다.

## 기록 원칙

- 하루에 이해한 개념 하나 또는 해결한 문제 하나를 남깁니다.
- 코드가 있다면 입력과 결과, 그렇게 동작하는 이유를 함께 적습니다.
- 실행하지 않은 코드는 실행했다고 표시하지 않습니다.
- 팀 프로젝트는 기존 브랜치와 리뷰 절차를 따릅니다. 이 저장소에는 필요한 학습 정리를 남깁니다.
- 비밀번호, 토큰, 개인정보, 원본 강의자료는 올리지 않습니다.

## 잔디 반영 조건

GitHub에 연결된 작성자 이메일을 사용하고, 포크가 아닌 저장소의 기본 브랜치에 커밋이 반영되어야 합니다. 이 저장소의 기본 브랜치는 `main`입니다. 컴퓨터에서 한 커밋은 push까지 해야 GitHub에 올라갑니다. GitHub 화면에서 작성하고 커밋했다면 별도 push는 필요 없습니다. 반영에는 최대 24시간이 걸릴 수 있습니다.

- [GitHub 기여 인정 조건](https://docs.github.com/en/account-and-profile/reference/profile-contributions-reference)
- [기여가 표시되지 않을 때](https://docs.github.com/en/account-and-profile/how-tos/contribution-settings/troubleshooting-missing-contributions)
