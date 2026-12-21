# Korean Message Examples

Read this file when the message is Korean. The examples show the register and the detail structures; they are not templates. Every scenario, name, system, and number is invented for this file.

## Contents

- [Register](#register)
- [Answer with reasons](#answer-with-reasons)
- [Request with reasons](#request-with-reasons)
- [Diagnosis handed to another team](#diagnosis-handed-to-another-team)
- [Numbered items per owner](#numbered-items-per-owner)
- [Split channel post](#split-channel-post)

## Register

The examples use the polite informal style common in Korean workplace chat. Follow the thread's own register when it differs.

- **Endings.** Statements end in `~해요`, `~있어요`, `~돼요`. Offers end in `~드릴게요` or `~할게요`. Requests end in `~주실 수 있을까요?`, `~부탁드려요`, or `~알려 주시면 감사하겠습니다`. Hedged judgments end in `~로 보여요` or `~인 것 같아요`. Do not write the body in `~합니다` style or in plain speech.
- **Address.** Colleagues are addressed by nickname through a mention, with no honorific suffix.
- **Lead.** The lead is slightly looser than the detail and may carry the user's own turn of phrase (`~긴 해요`, `~네요`). It states the position or the ask first.
- **Detail.** The detail is neutral and compact: the conclusion first, then bullets of one sentence each. Technical nouns stay in their original form, and identifiers are marked as code.
- **Disclosure.** One plain sentence, for example `상세한 내용은 에이전트가 정리한 것을 전달드릴게요.` or `아래는 에이전트가 정리한 내용이니 참고해 주세요.`

## Answer with reasons

Use when someone asks why the team does something a certain way. The lead gives the user's position and what they want from the reader; the detail gives the reasons.

```text
@테오 색인 배치는 새 스케줄러가 나오기 전에 만든 거라 아직 예전 방식으로 돌고 있긴 해요. 지금은 옮기지 않는 편이 낫다고 보고 있는데, 플랫폼 쪽에서 권장하는 방향이 있으면 알려 주세요.
아래는 에이전트가 정리한 내용이니 참고해 주세요.

> 색인 배치는 매일 03:00에 상품 문서 전체를 다시 만들고, 끝나면 별칭을 새 색인으로 바꿔요.
> 새 스케줄러로 옮기지 않은 이유는 세 가지예요.
> • 새 스케줄러는 작업 하나의 실행 시간을 30분으로 제한하는데, 전체 색인은 평균 48분이 걸려요.
> • 별칭 교체는 색인 작업이 끝난 직후에 이어서 실행돼야 하는데, 작업 간 의존 관계 설정을 아직 지원하지 않아요.
> • 실패했을 때 중간부터 다시 시작하는 기능을 지금 배치가 직접 갖고 있어요.
> 그래서 실행 시간 제한을 작업별로 늘릴 수 있게 되면 그때 옮기는 것이 좋아 보여요.
```

## Request with reasons

Use when the user asks another team to change something. The lead says what already works and what is still needed; the detail separates the request from the reasons and ends with what the user will do next.

```text
@모나 확인해 봤는데 목록 조회는 잘 동작해요.
그런데 제가 필요한 건 기간을 지정해서 내보내는 기능이라, 내보내기 API에도 기간 필터를 추가해 주실 수 있을까요? 상세한 내용은 에이전트가 정리한 것을 전달드릴게요.

> _요청:_ 목록 API에 있는 `from`/`to` 필터를 내보내기 API(`/exports`)에도 똑같이 적용해 주실 수 있을까요? 지금은 같은 파라미터를 보내면 `400 unknown parameter`가 와요.
>
> _이유:_ 기간 필터가 없어서 다음 두 가지가 막혀 있어요.
> • 월별 정산 검증: 한 달 치만 필요한데 전체를 내려받아야 해서 한 번에 약 12분이 걸려요.
> • 재시도: 중간에 끊기면 처음부터 다시 받아야 해요.
>
> 열어 주시면 지난달 데이터로 호출해 보고 결과를 이 스레드에 남길게요. 가능 여부와 대략적인 일정을 알려 주시면 감사하겠습니다.
```

## Diagnosis handed to another team

Use when the user passes an investigation to the people who can fix the cause. The lead states the suspected cause and the ask in the user's words; the detail gives the conclusion, the evidence, and what remains uncertain.

```text
@루카 매장 계정 중 한 곳만 정산 리포트가 비어 있다는 문의가 있었는데요. 리포트 쪽 문제가 아니라 매장 등록 정보의 시간대 값이 비어 있어서 생기는 문제로 보여요. 해당 매장의 시간대 값을 채워 주실 수 있을까요?
그리고 같은 문제가 다시 생기지 않게 등록 단계에서 막아 주시면 좋겠어요.

아래는 제가 받은 에이전트 답변인데 확인할 때 활용해 주세요.

> 결론
> 리포트 생성은 정상이에요. 집계 구간을 매장의 시간대로 계산하는데, 이 매장만 시간대 값이 비어 있어서 구간이 0건으로 계산되고 있어요.
> 근거
> • 리포트 작업 로그를 보면 이 매장만 `window=null`로 기록되고, 같은 날 다른 매장 214곳은 정상이에요.
> • 이 매장은 지난주 일괄 등록으로 만들어졌고, 그때 등록한 37곳 중 시간대 값이 빈 곳은 이 한 곳이에요.
> • 주문 데이터 자체는 있어요. 같은 기간을 직접 집계하면 128건이 나와요.
> 확인이 필요한 것
> 일괄 등록에서 왜 한 곳만 값이 빠졌는지는 확인하지 못했어요. 등록 파일 원본을 볼 권한이 없어서, 입력이 비어 있었는지 변환 중에 빠졌는지는 구분하지 못했어요.
```

## Numbered items per owner

Use when several people each need to act. The lead says what was checked and what is asked overall; the detail numbers one item per owner and mentions that owner in the item. The mentions sit inside the quote and still notify.

```text
공용 HTTP 클라이언트 3.0을 올리기 전에 쓰는 서비스 22곳의 설정을 대조해 봤어요. 대부분 그대로 올려도 되는데, 아래 세 곳은 올리기 전에 확인을 부탁드려요.
에이전트가 정리한 내용을 전달드릴게요.

> 1. _주문 서비스_ @제이드
> • 재시도 횟수를 설정 파일이 아니라 코드에서 직접 넘기고 있어요. 3.0에서는 이 인자가 없어져서 빌드가 실패해요.
> • 설정 파일의 `retry.max`로 옮기면 돼요.
>
> 2. _알림 서비스_ @테오
> • 타임아웃을 초 단위 숫자로 넘기고 있어요. 3.0은 밀리초로 해석해서, 그대로 올리면 5초가 5밀리초가 돼요.
> • 값을 `5000`으로 바꾸거나 단위를 붙인 `5s` 형식으로 써 주세요.
>
> 3. _검색 서비스_ @모나
> • 이번 변경과 상관없이 지금도 연결 풀 크기가 기본값(10)이라, 피크 시간에 대기가 생기는 것으로 보여요. 올리는 김에 같이 확인해 주시면 좋겠어요.
```

## Split channel post

Use for a new channel post over the split threshold, when the user chooses to split. The channel post is the lead alone and carries no disclosure. The thread reply opens with the disclosure and then quotes the detail.

Channel post:

```text
지난 분기 장애 회고에서 나온 조치 항목 중 아직 담당자가 없는 것들이 있어요. 각자 맡을 수 있는 항목이 있는지 스레드에서 확인 부탁드려요.
```

Thread reply:

```text
아래는 에이전트가 정리한 상세 내용이에요.

> 회고 문서 4건에서 조치 항목 19개를 모았고, 그중 7개에 담당자가 없어요.
> _알림_
> • 디스크 사용량 알림 기준을 80%에서 70%로 낮추기
> • 야간 알림이 당번에게만 가도록 경로 정리하기
> _배포_
> • 배포 직후 10분 동안 오류율을 자동으로 비교하기
> • 롤백 절차를 문서 한 곳으로 모으기
> _데이터_
> • 백업 복구를 분기마다 한 번 실제로 해 보기
> • 복구에 걸린 시간을 기록으로 남기기
> _공통_
> • 회고 조치 항목을 주간 회의에서 확인하기
> 이번 달 안에 담당자가 정해지지 않은 항목은 다음 회고에서 다시 논의할게요.
```
