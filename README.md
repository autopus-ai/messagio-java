# Messagio Java SDK

[![Maven Central](https://img.shields.io/maven-central/v/io.messag/messagio-java)](https://central.sonatype.com/artifact/io.messag/messagio-java)

[한국어](#한국어) · [English](#english)

## 한국어

Java 21 이상용 서버 SDK입니다. 런타임 의존성이 없습니다.

[소스 설치와 배포 현황](https://github.com/autopus-ai/messagio-docs) · [실행 예제](https://github.com/autopus-ai/messagio-examples) · [에이전트 스킬](https://github.com/autopus-ai/messagio-skills)

### 설치

아래 명령은 해당 버전이 레지스트리에 등록된 뒤 사용하세요. 등록 전에는 위 소스 설치 안내를 이용하세요.

```xml
<dependency>
  <groupId>io.messag</groupId>
  <artifactId>messagio-java</artifactId>
  <version>0.1.0</version>
</dependency>
```

### 첫 SMS 보내기

키는 콘솔 → 개발자 → API 키(`<key_id>.<secret>`, 서버에만 보관)에서 만듭니다.

```java
import dev.msgmcp.MsgmcpClient;
import dev.msgmcp.Models.*;
import java.util.Map;

var client = new MsgmcpClient("https://api.messag.io", "https://api.messag.io", System.getenv("MESSAGIO_API_KEY"));
var input = new Composition(System.getenv("MESSAGIO_SENDER_ID"), "+821012345678",
    Classification.TRANSACTIONAL, Mode.NORMAL, MessageType.SMS, null, "Hello from Messagio", Map.of(), null);
var message = client.send(input, "order-123-notice"); // persist the key: a retry with it never sends twice
System.out.println(message.messageId());
```

전체 메서드 목록과 오류·재시도 규칙은 [docs/REFERENCE.md](docs/REFERENCE.md)에 있습니다.

### 베타: 멤버(콘솔 세션) API

멤버 클라이언트(`MsgmcpMemberClient`, `Member*Api`)은(는) API 키가 아니라 콘솔 멤버 세션으로 워크스페이스 관리 기능을 부릅니다. **베타**이므로 1.0 전에 바뀔 수 있고 아래 버전 정책의 호환 약속에 포함되지 않습니다. 안정 공개 범위는 API 키 기능(메시지, 이메일, 푸시, CRM 수집, 웹훅)입니다.

- 문서: https://messag.io/developers
- API: https://api.messag.io
- 버전 정책: 0.x 동안에는 마이너 버전에서 호환되지 않는 변경이 있을 수 있고, CHANGELOG에 적습니다. 1.0.0부터는 SemVer를 따릅니다.
- 보안 문제는 [SECURITY.md](SECURITY.md)의 방법으로 비공개 신고해 주세요.

## English

Server SDK for Java 21+, no runtime dependencies.

[Build from source and check availability](https://github.com/autopus-ai/messagio-docs) · [Examples](https://github.com/autopus-ai/messagio-examples) · [Agent skills](https://github.com/autopus-ai/messagio-skills)

### Install

Use the following instructions once the version is listed in the registry. Until then, use the source guide above.

```xml
<dependency>
  <groupId>io.messag</groupId>
  <artifactId>messagio-java</artifactId>
  <version>0.1.0</version>
</dependency>
```

### Send your first SMS

Create the key in the console → Developers → API key (`<key_id>.<secret>`, server side only).

```java
import dev.msgmcp.MsgmcpClient;
import dev.msgmcp.Models.*;
import java.util.Map;

var client = new MsgmcpClient("https://api.messag.io", "https://api.messag.io", System.getenv("MESSAGIO_API_KEY"));
var input = new Composition(System.getenv("MESSAGIO_SENDER_ID"), "+821012345678",
    Classification.TRANSACTIONAL, Mode.NORMAL, MessageType.SMS, null, "Hello from Messagio", Map.of(), null);
var message = client.send(input, "order-123-notice"); // persist the key: a retry with it never sends twice
System.out.println(message.messageId());
```

Every method, error and retry rule is listed in [docs/REFERENCE.md](docs/REFERENCE.md).

### Beta: member (console session) API

The member client (`MsgmcpMemberClient`) and its `Member*Api` families call the console's workspace-management routes with a member session instead of an API key. They are **beta**: they may change before 1.0 and are excluded from the versioning promise below. The API-key operations (messages, email, push, CRM ingest, webhooks) are the stable public surface.

- Documentation: https://messag.io/developers
- API: https://api.messag.io
- Versioning: while on 0.x a minor release may break compatibility, always noted in the CHANGELOG. From 1.0.0 on the package follows SemVer.
- Report security issues privately as described in [SECURITY.md](SECURITY.md).

## License

Apache License 2.0; see [LICENSE](LICENSE) and [NOTICE](NOTICE). Copyright 2026 주식회사 메시지오 (Messagio Inc.).
