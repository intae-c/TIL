# 2026-11-30 | SQL 커서 흐름과 종료 처리 복습

[이전 기록](2026-11-29-cursor.md) · [전체 프로시저](emp_salrank.sql)

## 오늘의 정리 주제

급여 상위 3명을 조회하는 프로시저에서 OPEN, FETCH, 종료 판단, CLOSE가 어떤 순서로 실행되는지 살펴봅니다. 특히 행이 없을 때 마지막 값을 다시 처리하지 않도록 하는 이유를 정리합니다.

이 문서는 기존 코드와 공식 문서를 바탕으로 만든 복습 자료입니다. 아래 표는 코드를 따라 예상한 흐름이며, 실제 MySQL 실행 로그는 아닙니다.

## 단계별 역할

| 단계 | 코드 | 역할 |
| --- | --- | --- |
| 선언 | `DECLARE ... CURSOR FOR SELECT ...` | 어떤 조회 결과를 순회할지 정함 |
| 열기 | `OPEN emp_cursor;` | 조회 결과를 읽을 준비를 함 |
| 읽기 | `FETCH emp_cursor INTO ...;` | 다음 행을 읽어 변수에 넣음 |
| 종료 판단 | `IF done = 1 THEN LEAVE read_loop;` | 더 읽을 행이 없으면 반복을 끝냄 |
| 행 처리 | `INSERT INTO tmp_emp_salrank ...;` | 이번에 읽은 행을 결과용 임시 테이블에 보관 |
| 닫기 | `CLOSE emp_cursor;` | 커서를 닫음 |

## 핵심 코드

다음은 전체 프로시저에서 발췌한 흐름입니다. 이것만 따로 실행하는 스크립트는 아닙니다.

```sql
-- BEGIN 안의 선언부: 변수 → 커서 → 핸들러 순서
DECLARE done INT DEFAULT 0;

-- 변수 및 커서 선언 다음에 배치
DECLARE CONTINUE HANDLER FOR NOT FOUND SET done = 1;

-- 임시 테이블 준비 다음에 실행
OPEN emp_cursor;

read_loop: LOOP
    FETCH emp_cursor INTO v_empno, v_ename, v_sal;

    IF done = 1 THEN
        LEAVE read_loop;
    END IF;

    INSERT INTO tmp_emp_salrank (EMPNO, ENAME, SAL)
    VALUES (v_empno, v_ename, v_sal);
END LOOP;

CLOSE emp_cursor;
```

## done과 NOT FOUND의 관계

`done`은 직접 선언한 변수입니다. 처음에는 0이고, 더 읽을 행이 없을 때 핸들러가 1로 바꿉니다. MySQL이 `done`이라는 이름을 특별히 알아서 처리하는 것은 아닙니다.

`CONTINUE` 핸들러는 지정한 처리를 마친 뒤 프로그램 실행을 이어갑니다. 따라서 핸들러에서 `done = 1`로 바꿔도 반복문이 저절로 끝나지 않습니다. FETCH 다음의 IF 문이 이 값을 확인하고 LEAVE로 반복문을 종료합니다.

## 왜 FETCH 바로 뒤에서 종료를 판단할까?

더 읽을 행이 없는데 INSERT를 먼저 실행하면, 이전에 읽은 변수 값을 다시 넣는 문제가 생길 수 있습니다. 그래서 순서를 **FETCH → done 확인 → 이번 행 처리**로 둡니다.

예를 들어 커서가 반환할 행이 ALPHA, BETA, GAMMA 세 개라고 가정합니다.

| FETCH 시도 | 이번에 새로 읽은 행 | done | 이어지는 동작 |
| --- | --- | --- | --- |
| 1회 | ALPHA | 0 | ALPHA 삽입 |
| 2회 | BETA | 0 | BETA 삽입 |
| 3회 | GAMMA | 0 | GAMMA 삽입 |
| 4회 | 없음 | 1 | INSERT 전에 반복 종료 |

행을 세 번 읽었다는 사실만으로 종료를 알아차리는 구조가 아닙니다. 그다음 FETCH에서 더 읽을 행이 없다는 조건이 발생하면서 종료합니다.

## 데이터 수에 따른 예상 동작

현재 프로시저의 커서 조회에는 `LIMIT 3`이 있습니다.

| EMP 행 수 | 실제로 읽을 행 수 | 종료를 감지하는 FETCH | 결과 행 수 |
| --- | --- | --- | --- |
| 0개 | 0개 | 첫 번째 | 0개 |
| 2개 | 2개 | 세 번째 | 2개 |
| 3개 이상 | 3개 | 네 번째 | 3개 |

LIMIT 3은 최대 세 행을 뜻합니다. 원래 데이터가 두 행이면 세 행으로 늘어나지 않습니다.

## 1분 이해 점검

1. **done이 1로 바뀌면 무엇이 반복을 끝낼까?**  
   핸들러가 아닌, FETCH 뒤의 IF와 LEAVE가 끝냅니다.
2. **세 행을 읽는 예제에서 FETCH는 총 몇 번 시도할까?**  
   종료 감지를 포함해 네 번입니다.
3. **DECLARE 순서는 어떻게 둘까?**  
   변수·조건 선언 → 커서 선언 → 핸들러 선언 순서입니다.

## 다음에 실제로 확인할 것

- [ ] 실습 DB에서 `CALL emp_SalRank();`를 실행하고 결과 기록
- [ ] 결과를 같은 ORDER BY와 LIMIT을 사용한 SELECT와 비교
- [ ] 별도 실습 데이터로 0행·2행 조건 확인

아직 실행 결과와 이해 점검 답변을 별도로 기록하지 않았습니다.

## 참고한 공식 문서

- [MySQL 8.0 — Cursors](https://dev.mysql.com/doc/refman/8.0/en/cursors.html)
- [MySQL 8.0 — Cursor FETCH Statement](https://dev.mysql.com/doc/refman/8.0/en/fetch.html)
- [MySQL 8.0 — DECLARE HANDLER](https://dev.mysql.com/doc/refman/8.0/en/declare-handler.html)
