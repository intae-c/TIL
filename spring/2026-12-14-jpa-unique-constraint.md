# 2026-12-14 · JPA와 복합 UNIQUE 제약으로 중복 저장 막기

[지난 녹음 재전송 테스트](2026-12-10-audio-deduplication-test.md)에서는 저장된 분석 결과를 재사용하는 Service의 분기를 확인하는 예제를 다뤘습니다. 이번에는 동일한 이벤트 ID와 SHA-256 해시로 두 요청이 거의 동시에 들어오는 상황을 가정합니다.

## 조회 후 저장할 때 생길 수 있는 문제

| 순서 | 요청 A | 요청 B |
| --- | --- | --- |
| 1 | 중복 결과 조회 → 없음 | |
| 2 | | 중복 결과 조회 → 없음 |
| 3 | 신규 결과 저장 | |
| 4 | | 신규 결과 저장 시도 |

두 요청은 각자의 조회 시점에 결과가 없었으므로 둘 다 저장을 시도할 수 있습니다. 데이터베이스가 이벤트 ID와 해시의 조합을 유일하게 유지하도록 제약을 추가합니다.

## JPA 엔티티에 복합 UNIQUE 선언하기

아래는 중복 검사 키를 관리하는 단순화된 엔티티 예제입니다.

```java
import jakarta.persistence.*;

@Entity
@Table(name = "audio_processing",
       uniqueConstraints = @UniqueConstraint(
           name = "uk_event_audio",
           columnNames = {"event_id", "sha256"}))
public class AudioProcessing {
    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(name = "event_id", nullable = false)
    private Long eventId;

    @Column(name = "sha256", nullable = false, length = 64)
    private String sha256;

    protected AudioProcessing() {}

    public AudioProcessing(Long eventId, String sha256) {
        this.eventId = eventId;
        this.sha256 = sha256;
    }
}
```

위 선언은 두 컬럼의 조합에 대한 제약을 생성 DDL에 포함합니다. 이미 존재하는 MySQL 테이블에는 실제 스키마에 제약이 적용되도록 마이그레이션도 관리해야 합니다.

```sql
ALTER TABLE audio_processing
    ADD CONSTRAINT uk_event_audio UNIQUE (event_id, sha256);
```

마이그레이션 전에 중복된 행이 존재하는지 확인합니다. 예제에서는 두 컬럼을 NOT NULL로 관리합니다.

## 중복 요청을 받았을 때 처리하는 순서

1. 분석 전에 이벤트 ID와 해시의 조합을 처리 예약 행으로 저장합니다.
2. 예약 트랜잭션이 성공적으로 커밋된 요청이 분석 작업을 수행합니다.
3. 이미 같은 키의 예약이 있는 요청은 기존 처리 상태나 완료된 결과를 조회합니다.

JPA의 `saveAndFlush()`는 저장하고 변경을 DB에 동기화하지만 트랜잭션의 커밋이 끝났다는 의미는 아닙니다. 예약 충돌로 트랜잭션이 실패했다면 종료된 뒤 새 트랜잭션에서 기존 처리 상태를 확인합니다. 다른 무결성 오류와 중복 키 오류도 구분해야 합니다.

## 실제로 어디까지 보장할까?

| 상황 | 기대 결과 |
| --- | --- |
| 이벤트 42 + 해시 A를 두 번 저장 | 같은 키의 행은 한 개만 저장 가능 |
| 이벤트 42 + 해시 A, 이벤트 42 + 해시 B | 두 행 저장 가능 |
| 이벤트 42 + 해시 A, 이벤트 43 + 해시 A | 두 행 저장 가능 |

UNIQUE 제약은 중복 행을 막습니다. 분석이 끝나기 전에 서버가 내려가거나 알림 전송 후 실패하는 상황까지 처리하려면 예약 상태, 재시도 정책, 알림의 중복 처리까지 추가로 설계해야 합니다. 위 내용은 학습용 설계이며 실제 DataCat DB를 변경하거나 동시성 테스트를 실행한 기록은 아닙니다.

## 참고 자료

- [Jakarta Persistence UniqueConstraint](https://jakarta.ee/specifications/persistence/3.2/apidocs/jakarta.persistence/jakarta/persistence/UniqueConstraint.html)
- [Spring Data JPA JpaRepository API](https://docs.spring.io/spring-data/jpa/docs/current/api/org/springframework/data/jpa/repository/JpaRepository.html)
