-- MySQL 8.0 학습 예제
-- EMP(EMPNO, ENAME, SAL)가 있는 실습 데이터베이스를 선택한 뒤 실행합니다.
-- 같은 이름의 프로시저가 있으면 아래 정의로 교체합니다.
-- EMP 원본 데이터는 변경하지 않습니다.

DROP PROCEDURE IF EXISTS emp_SalRank;

DELIMITER //

CREATE PROCEDURE emp_SalRank()
BEGIN
    DECLARE done INT DEFAULT 0;
    DECLARE v_empno INT;
    DECLARE v_ename VARCHAR(100);
    DECLARE v_sal DECIMAL(7, 2);

    DECLARE emp_cursor CURSOR FOR
        SELECT EMPNO, ENAME, SAL
        FROM EMP
        ORDER BY SAL DESC, EMPNO ASC
        LIMIT 3;

    DECLARE CONTINUE HANDLER FOR NOT FOUND SET done = 1;

    DROP TEMPORARY TABLE IF EXISTS tmp_emp_salrank;

    CREATE TEMPORARY TABLE tmp_emp_salrank (
        EMPNO INT,
        ENAME VARCHAR(100),
        SAL DECIMAL(7, 2)
    );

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

    SELECT ENAME, SAL
    FROM tmp_emp_salrank
    ORDER BY SAL DESC, EMPNO ASC;

    DROP TEMPORARY TABLE tmp_emp_salrank;
END //

DELIMITER ;

CALL emp_SalRank();
