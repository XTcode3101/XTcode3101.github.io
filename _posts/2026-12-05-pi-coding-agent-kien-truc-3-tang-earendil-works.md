---
title: Tổng quan Pi Coding Agent
description: "Mổ xẻ Pi Coding Agent của Earendil Works qua 3 tầng chính Pi AI, Pi Agent Core và Pi Coding Agent: Agent Loop, hooks, công cụ tích hợp và compaction."
date: 2026-12-05 09:00:00 +0700
categories:
  - AI & Agent
  - Coding Agent
tags:
  - pi-coding-agent
  - agent-harness
  - agent-loop
  - compaction
  - mcp
pin: false
toc: true
media_subpath: /assets/img/posts/
---

Chào anh em yêu công nghệ! Hôm nay mình muốn giới thiệu một cái tên khá thú vị trong làng AI agent cho lập trình viên: **Pi Coding Agent**, do **Earendil Works** phát triển. Pi là một khung tác tử AI (Agent Harness) tối giản nhưng có khả năng mở rộng cao. Với Pi, bạn giao một mục tiêu và một thư mục làm việc, còn phần "tay chân" như đọc code, sửa code, chạy lệnh sẽ do agent lo. Cùng mình mổ xẻ xem bên trong nó được ghép từ những mảnh nào nhé.

---

### Tổng quan

Triết lý cốt lõi của Pi nghe rất dễ chịu: **tùy biến theo quy trình sẵn có của lập trình viên, chứ không ép lập trình viên phải thay đổi thói quen làm việc theo công cụ.**

Khi được trao một mục tiêu (goal) cùng một thư mục làm việc (workspace), Pi có thể:

- Tự động kiểm tra cấu trúc thư mục và đọc nội dung tệp tin.
- Chỉnh sửa, tái cấu trúc mã nguồn.
- Thực thi trực tiếp các câu lệnh trong terminal/hệ điều hành.
- Tự giải quyết các chuỗi tác vụ lập trình phức tạp gồm nhiều bước (multi-step tasks).

Bức tranh tổng thể của hệ thống được minh họa ở hình dưới đây.

![Toàn cảnh Pi Coding Agent](pi-overview.png)
*Toàn cảnh Pi Coding Agent: từ mục tiêu của người dùng đến các hành động trên workspace.*

Để dùng thành thạo Pi, ta cần nắm 3 thư viện thành phần tạo nên kiến trúc phân tầng của toàn hệ thống:

- **Pi AI**: lớp trừu tượng hóa giao tiếp với mô hình ngôn ngữ lớn (LLM), chuẩn hóa kết nối với hơn 30 nhà cung cấp AI phổ biến.
- **Pi Agent Core**: cung cấp vòng lặp Agent độc lập (Agent Loop), quản lý trạng thái (`AgentState`) và điều phối vòng đời thực thi.
- **Pi Coding Agent**: đóng gói sức mạnh của hai tầng dưới thành một trợ lý lập trình chuyên sâu, có sẵn môi trường tương tác với dự án phần mềm.

Ta sẽ đi từ tầng dưới cùng lên, bắt đầu với nơi mọi cuộc "nói chuyện" với model diễn ra.

### Pi AI

`@earendil-works/pi-ai` cung cấp một API chung để ứng dụng gọi model từ nhiều provider. Phản hồi được trả dần qua stream, gồm văn bản, phần suy luận (nếu provider cung cấp) và các sự kiện gọi tool. Chi tiết xem tại [Pi AI README v1.0.0](https://github.com/earendil-works/pi/blob/v1.0.0/packages/ai/README.md).

#### Các kiểu dữ liệu chính

Muốn nói chuyện với nhiều model khác nhau bằng một "ngôn ngữ chung", trước hết cần thống nhất vài kiểu dữ liệu nền tảng:

| Kiểu | Ý nghĩa |
| --- | --- |
| `Model` | `id`, `name` nhận diện model. `provider`, `api`, `baseUrl` xác định cách kết nối. `input` cho biết model nhận văn bản hay hình ảnh. `contextWindow` là sức chứa ngữ cảnh, `maxTokens` là giới hạn token đầu ra, `reasoning` cho biết khả năng suy luận và `cost` mô tả đơn giá token. ([Mã nguồn](https://github.com/earendil-works/pi/blob/v1.0.0/packages/ai/src/types.ts#L1042-L1072)) |
| `Context` | Dữ liệu cho một lượt gọi model. `messages` là lịch sử đầu vào. `systemPrompt` và `tools` là tùy chọn. Pi đưa hai trường này vào `SystemMessage` đầu tiên khi chuẩn hóa context trước khi gọi provider. ([Mã nguồn](https://github.com/earendil-works/pi/blob/v1.0.0/packages/ai/src/types.ts#L682-L698)) |
| `Tool` | Khai báo công cụ cho model. `name` là tên, `description` mô tả chức năng, `parameters` mô tả cấu trúc đầu vào. Ví dụ, dùng TypeBox để khai báo `path` của tool `read` là chuỗi. ([Mã nguồn](https://github.com/earendil-works/pi/blob/v1.0.0/packages/ai/src/types.ts#L672-L677) · [Khai báo tool](https://github.com/earendil-works/pi/blob/v1.0.0/packages/ai/README.md#defining-tools)) |
| `ToolCall` | Lời gọi cụ thể nằm trong `AssistantMessage.content`. `id` dùng để ghép với kết quả, `name` chọn tool, còn `arguments` chứa giá trị thực tế, chẳng hạn `{ "path": "README.md" }`. Agent Core kiểm tra `arguments` theo `parameters` sau khi nhận lời gọi và trước khi thực thi tool. ([Kiểu ToolCall](https://github.com/earendil-works/pi/blob/v1.0.0/packages/ai/src/types.ts#L394-L401) · [Kiểm tra đối số](https://github.com/earendil-works/pi/blob/v1.0.0/packages/agent/src/agent-loop.ts#L667-L681)) |

Có "từ vựng" rồi, giờ đến "các câu thoại" trong một cuộc hội thoại.

#### Các loại message

| Kiểu | Vai trò | Ví dụ |
| --- | --- | --- |
| `SystemMessage` | `system` mang chỉ dẫn hệ thống và khai báo tool. | "Trả lời ngắn gọn", kèm khai báo tool `read`. |
| `UserMessage` | `user` mang đầu vào của người dùng. | "Đọc README rồi tóm tắt". |
| `AssistantMessage` | `assistant` mang phản hồi của model dưới dạng các block như văn bản, phần suy luận hoặc `toolCall`. | Model yêu cầu `read` với `path: "README.md"`. |
| `ToolResultMessage` | `toolResult` mang kết quả chạy tool. `toolCallId` khớp với `ToolCall.id`, còn `isError` cho biết tool có lỗi hay không. | Nội dung README được đưa vào context để model viết bản tóm tắt. |

Định nghĩa đầy đủ có ở [các kiểu Message trong Pi AI v1.0.0](https://github.com/earendil-works/pi/blob/v1.0.0/packages/ai/src/types.ts#L474-L575).

Nhưng biết gọi model thôi chưa đủ. Ai sẽ nhớ lịch sử, ai chạy tool, và ai quyết định khi nào dừng? Đó là việc của tầng tiếp theo.

### Pi Agent Core

`@earendil-works/pi-agent-core` là lõi điều phối phần việc giữa các lượt gọi model. Nó giữ lịch sử hội thoại, dùng hàm stream của Pi AI để gọi model và chạy các tool do ứng dụng cung cấp. Nếu model yêu cầu đọc `README.md`, Agent Core chạy công cụ đọc tệp rồi đưa kết quả vào lượt gọi kế tiếp. Xem thêm [Agent Core README](https://github.com/earendil-works/pi/blob/v1.0.0/packages/agent/README.md#quick-start).

#### 1. Trạng thái của Agent

`agent.state` cho ứng dụng biết Agent **đang dùng gì** (model, tools, lịch sử `messages`) và **đang làm gì** (`isStreaming`, message đang nhận và tập `pendingToolCalls`). Ứng dụng có thể dùng `agent.subscribe()` để cập nhật giao diện mỗi khi trạng thái thay đổi theo sự kiện ([cập nhật trạng thái theo sự kiện](https://github.com/earendil-works/pi/blob/v1.0.0/packages/agent/src/agent.ts#L519-L579)).

Biết trạng thái rồi, ta đến trái tim của hệ thống: vòng lặp.

#### 2. Agent Loop gồm Run và Turn

Một **Run** là một lần chạy của Agent. Mỗi **Turn** trong Run gồm một lượt gọi model và việc xử lý các tool call từ phản hồi đó (nếu có). Mã nguồn tương ứng: [khởi động vòng lặp](https://github.com/earendil-works/pi/blob/v1.0.0/packages/agent/src/agent-loop.ts#L95-L118) và [xử lý tool, đóng Turn](https://github.com/earendil-works/pi/blob/v1.0.0/packages/agent/src/agent-loop.ts#L224-L271).

Sơ đồ dưới đây vẽ lại toàn bộ chuỗi sự kiện của một Run, từ lúc mở đến lúc kết thúc.

![Vòng lặp Agent Loop của Pi](pi-agent-loop.png)
*Vòng lặp Agent Loop: Run chứa nhiều Turn, mỗi Turn là một lượt gọi model kèm xử lý tool.*

Đi theo sơ đồ, ta có 4 bước:

1. **Mở Run.** `agent.prompt()` bắt đầu lần chạy. Vòng lặp phát `agent_start` rồi `turn_start` cho Turn đầu tiên ([khởi động](https://github.com/earendil-works/pi/blob/v1.0.0/packages/agent/src/agent-loop.ts#L95-L118)).
2. **Gọi model.** Agent gửi context và nhận phản hồi qua stream. `message_end` chốt phản hồi hoàn chỉnh của lượt đó ([stream phản hồi](https://github.com/earendil-works/pi/blob/v1.0.0/packages/agent/src/agent-loop.ts#L355-L436)).
3. **Xử lý tool và đóng Turn.** Nếu model gọi `read`, Agent thêm kết quả thực thi vào context dưới dạng `toolResult`. Sau khi xử lý các lời gọi của lượt đó, Agent phát `turn_end`. Nếu model trả lời trực tiếp, Turn có thể kết thúc mà không cần chạy tool ([chạy tool và đóng Turn](https://github.com/earendil-works/pi/blob/v1.0.0/packages/agent/src/agent-loop.ts#L240-L271)).
4. **Lặp hoặc kết thúc.** Agent có thể mở Turn mới để model đọc `toolResult` và viết tóm tắt. Khi vòng lặp dừng, Agent phát `agent_end`, rồi về idle sau khi xử lý xong các listener của sự kiện này ([điều kiện lặp và dừng](https://github.com/earendil-works/pi/blob/v1.0.0/packages/agent/src/agent-loop.ts#L260-L298) · [dọn trạng thái Run](https://github.com/earendil-works/pi/blob/v1.0.0/packages/agent/src/agent.ts#L519-L533)).

Vòng lặp chạy trơn tru, nhưng làm sao để "cắm" công cụ và "gác cổng" cho chúng? Đó là lúc `AgentTool` và hooks xuất hiện.

#### 3. AgentTool và hooks

**`AgentTool`** kết hợp khai báo cho model (`name`, `description`, `parameters`) với mã thực thi (`execute`). Ví dụ, model thấy tool `read` nhận `path` kiểu chuỗi. Khi model trả về lời gọi với `{ "path": "README.md" }`, Agent kiểm tra đối số rồi mới gọi `execute` nếu lời gọi được phép. `label` là tên hiển thị. Nếu cấu hình hoặc một tool đặt chế độ `sequential`, cả nhóm tool call trong Turn sẽ chạy tuần tự ([README](https://github.com/earendil-works/pi/blob/v1.0.0/packages/agent/README.md) · [chọn chế độ chạy tool](https://github.com/earendil-works/pi/blob/v1.0.0/packages/agent/src/agent-loop.ts#L473-L488) · [kiểm tra đối số](https://github.com/earendil-works/pi/blob/v1.0.0/packages/agent/src/agent-loop.ts#L662-L718)).

**Hook** là callback cho phép ứng dụng can thiệp vào một bước của Agent Loop:

- `beforeToolCall` nhận lời gọi và đối số đã kiểm tra. Nó có thể chặn thao tác, ví dụ từ chối đọc tệp ngoài workspace.
- `afterToolCall` nhận thêm kết quả và cờ `isError`. Nó có thể thay nội dung trước khi Agent tạo `toolResult`.
- Cả hai nhận `AgentContext` của vòng lặp và có thể nhận `AbortSignal`.

Tham khảo [kiểu dữ liệu và chữ ký hook](https://github.com/earendil-works/pi/blob/v1.0.0/packages/agent/src/types.ts#L98-L123) và [hợp đồng tool hooks](https://github.com/earendil-works/pi/blob/v1.0.0/packages/agent/src/types.ts#L294-L315).

Còn một tình huống thực tế: agent đang hì hục làm việc mà bạn muốn chen vào một câu thì sao?

#### 4. Hàng đợi tin nhắn

Pi giải quyết bằng hai hàng đợi:

- `steer()` xếp chỉ dẫn cho Turn tiếp theo, sau khi Agent xử lý xong tool call của Turn hiện tại.
- `followUp()` xếp tin nhắn để xử lý khi vòng Turn hết việc. Tin nhắn này có thể mở thêm Turn trong cùng Run.
- `steeringMode` và `followUpMode` cấu hình riêng cho từng hàng đợi. `"one-at-a-time"` (mặc định) lấy một tin nhắn mỗi lần. `"all"` lấy hết các tin nhắn đang chờ trong một lần và đưa chúng vào context dưới dạng các message riêng.

Xem thêm: [hàng đợi và chế độ lấy tin nhắn](https://github.com/earendil-works/pi/blob/v1.0.0/packages/agent/README.md) · [cách vòng lặp xử lý hàng đợi](https://github.com/earendil-works/pi/blob/v1.0.0/packages/agent/src/agent-loop.ts#L190-L201) · [điều kiện chuyển Turn](https://github.com/earendil-works/pi/blob/v1.0.0/packages/agent/src/agent-loop.ts#L269-L298).

Đến đây ta đã có một "bộ não" biết gọi model và chạy tool. Việc còn lại là gắn nó vào một dự án phần mềm thật. Đó là vai trò của tầng trên cùng.

### Pi Coding Agent

`@earendil-works/pi-coding-agent` là tầng ứng dụng làm việc với thư mục dự án. CLI hoặc SDK khởi tạo một `AgentSession` để kết nối lịch sử, tài nguyên, model và công cụ với vòng lặp của Pi Agent Core ([CLI và SDK](https://github.com/earendil-works/pi/blob/v1.0.0/packages/coding-agent/docs/cli-integration.md) · [khởi tạo phiên](https://github.com/earendil-works/pi/blob/v1.0.0/packages/coding-agent/src/core/sdk.ts#L167-L184)).

Hình dưới đây cho thấy các mô-đun trong tầng này nối với nhau ra sao.

![Kiến trúc Pi Coding Agent](pi-coding-agent-architecture.png)
*Kiến trúc Pi Coding Agent: các mô-đun xoay quanh `AgentSession`.*

#### 1. Các mô-đun chính

| Mô-đun | Vai trò trong một phiên làm việc |
| --- | --- |
| **CLI và SDK** | CLI nhận lệnh và chọn chế độ interactive, print, JSON hoặc RPC. Ứng dụng TypeScript có thể dùng SDK và gọi `createAgentSession()` trực tiếp. Các điểm vào dùng chung cơ chế quản lý phiên. ([CLI Integration](https://github.com/earendil-works/pi/blob/v1.0.0/packages/coding-agent/docs/cli-integration.md) · [SDK](https://github.com/earendil-works/pi/blob/v1.0.0/packages/coding-agent/docs/sdk.md)) |
| **`AgentSession`** | Là đầu mối của một cuộc hội thoại. Nó tiếp nhận prompt, áp dụng tài nguyên, kết nối model và tool với Agent Core, rồi chuyển sự kiện về CLI hoặc ứng dụng. Ví dụ, UI có thể hiển thị từng đoạn phản hồi khi người dùng yêu cầu "đọc README rồi tóm tắt". ([Vòng đời phiên và sự kiện SDK](https://github.com/earendil-works/pi/blob/v1.0.0/packages/coding-agent/docs/sdk.md#session-lifecycle)) |
| **`SettingsManager` và `ResourceLoader`** | Settings cung cấp cấu hình theo người dùng và dự án. Resource loader tìm các tệp chỉ dẫn, skills, prompt templates, themes và extensions. Các tệp chỉ dẫn như `AGENTS.md` được đưa vào ngữ cảnh dưới dạng nội dung hướng dẫn. Với skill, system prompt chứa tên, mô tả và đường dẫn của các skill khả dụng. Khi một tác vụ cần skill cụ thể, model đọc `SKILL.md` để lấy hướng dẫn chi tiết, hoặc người dùng trực tiếp chọn bằng `/skill:name`. ([Cấu hình và tệp chỉ dẫn](https://github.com/earendil-works/pi/blob/v1.0.0/packages/coding-agent/docs/configuration.md) · [Cách nạp skill](https://github.com/earendil-works/pi/blob/v1.0.0/packages/coding-agent/docs/skills.md#understand-how-skills-load)) |
| **`SessionManager`** | Quản lý cây lịch sử phiên, thường lưu dưới dạng JSONL. Khi mở lại hoặc đổi nhánh, nó dựng ngữ cảnh cho model từ nhánh đang chọn và các bản tóm tắt compaction liên quan. Các nhánh khác vẫn nằm trong lịch sử phiên. ([Lưu và khôi phục phiên](https://github.com/earendil-works/pi/blob/v1.0.0/packages/coding-agent/docs/sdk.md#session-storage)) |
| **`ModelRuntime`** | Quản lý các model khả dụng và thông tin xác thực. SDK chọn model cho phiên, rồi chuyển mỗi lượt gọi qua `modelRuntime.streamSimple()`. Pi AI thực hiện phần giao tiếp với provider và chuẩn hóa phản hồi. ([Khởi tạo và chọn model](https://github.com/earendil-works/pi/blob/v1.0.0/packages/coding-agent/src/core/sdk.ts#L167-L222) · [Nối Agent với ModelRuntime](https://github.com/earendil-works/pi/blob/v1.0.0/packages/coding-agent/src/core/sdk.ts#L367-L387)) |
| **Tools, extensions và MCP** | Coding Agent cung cấp công cụ thao tác với workspace. Extension có thể đăng ký tool và xử lý sự kiện như `tool_call`, `tool_result`. MCP kết nối server và đưa tool vào phiên theo chế độ hiển thị đã cấu hình. Agent Core thực thi lời gọi từ model qua vòng lặp. ([Extensions](https://github.com/earendil-works/pi/blob/v1.0.0/packages/coding-agent/docs/extensions.md) · [MCP tool exposure](https://github.com/earendil-works/pi/blob/v1.0.0/packages/coding-agent/docs/mcp.md#control-tool-exposure) · [Agent Loop](https://github.com/earendil-works/pi/blob/v1.0.0/packages/agent/src/agent-loop.ts#L240-L271)) |

Gói gọn lại, luồng chính là **CLI hoặc SDK → AgentSession → Agent Core → Pi AI**. Khi model gọi `read`, Agent Core dùng tool do Coding Agent cung cấp rồi đưa kết quả vào Turn tiếp theo ([ghép phiên và Agent](https://github.com/earendil-works/pi/blob/v1.0.0/packages/coding-agent/src/core/sdk.ts#L367-L438) · [luồng tool call](https://github.com/earendil-works/pi/blob/v1.0.0/packages/agent/src/agent-loop.ts#L240-L271)).

Nhắc đến tool, hãy xem Pi trang bị sẵn những "dụng cụ" nào.

#### 2. Công cụ tích hợp

| Nhóm | Công cụ |
| --- | --- |
| Bật mặc định | `read`, `bash`, `edit`, `write` |
| Có thể bật thêm | `grep`, `find`, `ls`, `powershell` |
| Do ứng dụng hoặc tích hợp cung cấp | Tool từ extension, MCP server hoặc tùy chọn SDK `customTools` |

##### `read` · Đọc tệp

- Đọc văn bản và hình ảnh. Tool có thể đổi kích thước ảnh và thông báo khi model không hỗ trợ đầu vào hình ảnh.
- Đọc từng phần bằng `offset` (đếm từ 1) và `limit`. Khi kết quả bị cắt, thông báo chỉ ra `offset` để đọc tiếp, chẳng hạn `Use offset=501 to continue`.
- `ReadOperations` là điểm thay thế lớp I/O, chẳng hạn khi tích hợp nguồn tệp từ xa. Renderer định dạng kết quả để hiển thị trên UI.

##### `write` · Tạo hoặc ghi đè tệp

- Tạo tệp mới hoặc thay toàn bộ nội dung tệp. Tool tự tạo thư mục cha còn thiếu.
- `withFileMutationQueue` điều phối các thao tác sửa cùng một tệp để giảm xung đột khi tool chạy đồng thời.
- `throwIfAborted()` kiểm tra tín hiệu hủy quanh các thao tác I/O.

##### `edit` · Sửa từng đoạn

- Thay `oldText` bằng `newText`. Dùng `edits[]` để sửa nhiều vị trí trong một lần gọi.
- `prepareEditArguments` chuẩn bị đầu vào. Tool xử lý BOM và giữ kiểu xuống dòng của tệp (`\r\n` hoặc `\n`).
- Kết quả có diff và unified patch để xem những dòng đã thay đổi.

##### `bash` · Chạy lệnh shell

- Chạy lệnh trong tiến trình con và truyền output dần lên UI.
- Khi output bị cắt, giữ phần cuối và lưu output đầy đủ vào tệp tạm `pi-bash-*.log`.
- Khi hết thời gian hoặc bị hủy, tool dùng `killProcessTree` để dừng cả cây tiến trình.
- Cung cấp biến môi trường của phiên, chẳng hạn `PI_SESSION_ID` và `PI_MODEL`.

##### Công cụ bổ trợ

Dùng `grep` để tìm trong nội dung tệp, `find` để tìm theo đường dẫn, `ls` để liệt kê thư mục và `powershell` để chạy lệnh PowerShell.

Có đủ tool rồi, câu hỏi tiếp theo là Coding Agent "cắm" các hook của Agent Core vào những điểm nào.

#### 3. Coding Agent dùng hooks ở đâu?

- **Trước khi gọi model**: SDK chuyển message bằng `convertToLlm` và nối `streamFn` với `ModelRuntime`. `AgentSession` có thể điều chỉnh context và chọn model cho request qua `prepareRequest` ([SDK nối model và stream](https://github.com/earendil-works/pi/blob/v1.0.0/packages/coding-agent/src/core/sdk.ts#L253-L387) · [chuẩn bị request](https://github.com/earendil-works/pi/blob/v1.0.0/packages/coding-agent/src/core/agent-session.ts#L716-L792)).
- **Khi chạy tool**: `beforeToolCall` cho phép áp dụng quy tắc kiểm tra lời gọi, còn `afterToolCall` cho phép sửa kết quả trước khi đưa vào hội thoại ([hợp đồng tool hooks](https://github.com/earendil-works/pi/blob/v1.0.0/packages/agent/src/types.ts#L294-L315) · [sự kiện extension](https://github.com/earendil-works/pi/blob/v1.0.0/packages/coding-agent/docs/extensions.md)).
- **Giữa các Turn**: `finishTurn` xử lý kết thúc lượt. `prepareNextTurn` có thể chuẩn bị lại context, chẳng hạn chạy compaction trước lượt sau. `agent.subscribe()` là đường nhận sự kiện để theo dõi tiến độ phiên ([ranh giới Turn](https://github.com/earendil-works/pi/blob/v1.0.0/packages/agent/src/agent-loop.ts#L169-L201) · [compaction](https://github.com/earendil-works/pi/blob/v1.0.0/packages/coding-agent/docs/compaction.md) · [sự kiện SDK](https://github.com/earendil-works/pi/blob/v1.0.0/packages/coding-agent/docs/sdk.md#subscribing-to-events)).

Nhắc đến compaction, đây chính là "cứu tinh" cho những phiên làm việc dài hơi.

#### 4. Compaction

Hội thoại càng dài thì context càng phình, và sớm muộn cũng chạm trần. **Compaction** là cơ chế giúp Agent tiếp tục làm việc trong tình huống đó. Thay vì giữ nguyên toàn bộ nội dung cũ trong ngữ cảnh, hệ thống tạo một bản tóm tắt có cấu trúc để giữ lại mục tiêu, tiến độ, quyết định và thông tin cần thiết cho các bước tiếp theo. Nhờ vậy, mô hình AI ở lượt kế tiếp có thể tiếp tục công việc đang dang dở.

Bản tóm tắt phải bao gồm:

- **Goal**: mục tiêu của người dùng.
- **Constraints & Preferences**: các ràng buộc và sở thích.
- **Progress**: những việc đã hoàn thành, đang thực hiện và bị chặn.
- **Key Decisions**: các quyết định quan trọng và lý do.
- **Next Steps**: những bước tiếp theo theo thứ tự.
- **Critical Context**: các thông tin thiết yếu cần giữ lại.

Yêu cầu đi kèm: giữ nội dung ngắn gọn, tuân thủ chính xác định dạng và bảo toàn các đường dẫn tệp, tên hàm cùng thông báo lỗi.

Về cơ chế kích hoạt: khi context vượt ngưỡng tối đa, hệ thống gọi một model con để tóm tắt và trả về đúng các trường thông tin ở trên.

### Thực hành cùng Pi

Đọc kiến trúc xong, cách nhớ lâu nhất là tự tay chạy lại. Mình đã gom tài liệu thực hành, report chi tiết, danh sách tài liệu chọn lọc và các sơ đồ (file `.drawio`) của Agent Loop cũng như kiến trúc Coding Agent vào một repo công khai: [XTcode3101/study-pi-earendil](https://github.com/XTcode3101/study-pi-earendil).

Gợi ý lộ trình thực hành:

1. Dùng bảng package trong [README gốc](https://github.com/earendil-works/pi/blob/v1.0.0/README.md) để chọn tầng phù hợp: chỉ gọi LLM (`pi-ai`), tự xây agent có tool (`pi-agent-core`) hay dùng coding session có sẵn (`pi-coding-agent`).
2. Mở [`agent-loop.ts`](https://github.com/earendil-works/pi/blob/v1.0.0/packages/agent/src/agent-loop.ts) và lần theo yêu cầu "đọc README rồi tóm tắt": ghi lại hai lượt gọi model và kết quả đọc tệp nằm giữa chúng.
3. Làm theo [ví dụ SDK](https://github.com/earendil-works/pi/blob/v1.0.0/packages/coding-agent/docs/sdk.md): tạo session bằng `createAgentSession()`, gửi câu hỏi bằng `session.prompt()`, lấy văn bản qua `getLastAssistantText()` và gọi `dispose()` trong `finally`. Sau đó đối chiếu các event nhận được với văn bản cuối cùng.

### Tài liệu tham khảo

- [Pi Coding Agent SDK](https://github.com/earendil-works/pi/blob/v1.0.0/packages/coding-agent/docs/sdk.md) (v1.0.0): vòng đời `AgentSession`, lưu trữ phiên.
- [Repo earendil-works/pi tại tag v1.0.0](https://github.com/earendil-works/pi/tree/v1.0.0) và các README: [pi-coding-agent](https://github.com/earendil-works/pi/blob/v1.0.0/packages/coding-agent/README.md), [pi-agent-core](https://github.com/earendil-works/pi/blob/v1.0.0/packages/agent/README.md), [pi-ai](https://github.com/earendil-works/pi/blob/v1.0.0/packages/ai/README.md).
- Tài liệu theo chủ đề: [Extensions](https://github.com/earendil-works/pi/blob/v1.0.0/packages/coding-agent/docs/extensions.md), [MCP](https://github.com/earendil-works/pi/blob/v1.0.0/packages/coding-agent/docs/mcp.md), [Skills](https://github.com/earendil-works/pi/blob/v1.0.0/packages/coding-agent/docs/skills.md), [Compaction](https://github.com/earendil-works/pi/blob/v1.0.0/packages/coding-agent/docs/compaction.md), [Cấu hình](https://github.com/earendil-works/pi/blob/v1.0.0/packages/coding-agent/docs/configuration.md).
- [Pi has a new home at Earendil](https://pi.dev/changelog/2026/5/7/pi-has-a-new-home): thông báo chuyển repo và đổi scope package sang `@earendil-works`.
- [Pi 1.0](https://earendil.com/posts/pi-1-0/): bản phát hành 1.0 của Earendil.

---

### Lời kết

Nhìn lại, Pi Coding Agent được dựng thành ba tầng gọn gàng:

- **Pi AI** gom hơn 30 provider về một API streaming thống nhất.
- **Pi Agent Core** lo vòng lặp Run/Turn, trạng thái, hook và hàng đợi `steer()`/`followUp()`.
- **Pi Coding Agent** nối tất cả với dự án thật qua `AgentSession`, bộ tool `read`/`write`/`edit`/`bash`, skills, extensions, MCP và compaction.

Nhờ cấu trúc phân tầng cộng với hệ thống hook, Pi dễ tùy biến theo đúng thói quen của bạn, đúng như triết lý ban đầu. Nếu bạn thích một agent nhỏ gọn, minh bạch và dễ "mổ xẻ" để xây công cụ riêng, Pi là một lựa chọn rất đáng thử.

Còn anh em thì sao? Bạn thích một agent đầy đủ tính năng ngay từ đầu, hay một harness tối giản để tự lắp ráp? Chia sẻ ở phần bình luận nhé. Hẹn gặp lại ở bài sau!
