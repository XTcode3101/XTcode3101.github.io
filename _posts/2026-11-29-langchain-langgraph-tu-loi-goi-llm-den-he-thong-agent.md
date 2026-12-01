---
title: "Tổng quan LangChain & LangGraph"
description: "Tổng hợp các khái niệm cốt lõi của LangChain (Agent, Models, Messages, Tools, Memory, Streaming, Structured Output, HITL) và LangGraph (State, Nodes & Edges, Checkpoint, Store, Interrupt) cùng 5 bước xây dựng workflow."
date: 2026-11-29 15:00:00 +0700
categories: [AI & Agent, LangChain]
tags: [langchain, langgraph, ai-agent, llm, workflow, human-in-the-loop]
pin: false
toc: true
media_subpath: /assets/img/posts/
---

Chào anh em yêu công nghệ! Hôm nay mình cùng đi một vòng qua hai cái tên gần như "không thể thiếu" khi xây dựng ứng dụng AI: **LangChain**, framework mã nguồn mở do Harrison Chase khởi xướng và ra mắt vào tháng 10/2022, và **LangGraph**, thư viện do chính đội ngũ LangChain phát triển, công bố vào đầu năm 2024. Nếu LangChain giúp ta lắp ráp model, tools và dữ liệu thành một agent chỉ trong vài dòng code, thì LangGraph mang đến khả năng điều phối những workflow nhiều bước, có trạng thái, có thể tạm dừng và tiếp tục một cách đáng tin cậy.

---

## I. LangChain — Bộ "đồ nghề" để lắp ráp một Agent

### I.1. Agent là gì, và thứ gì bao quanh nó?

Hãy bắt đầu với khái niệm **Agent**. Khác với một chatbot chỉ nhận câu hỏi và trả lời một lần, agent là một hệ thống trong đó model có khả năng **tự quyết định hành động**, gọi tools và lặp lại chu trình **suy luận → hành động → quan sát kết quả** cho đến khi hoàn thành nhiệm vụ hoặc chạm tới điều kiện dừng.

Sơ đồ dưới đây mô tả chính xác vòng lặp ấy: một request đi vào model, model quyết định thực hiện *action* bằng cách gọi tools, kết quả *observation* được đưa ngược trở lại model — và vòng lặp chỉ kết thúc khi model đủ tự tin đưa ra *result*.

![Agent loop: request → model → action → tools → observation → model → result](langchain-agent-loop.png)
*Vòng lặp cốt lõi của một agent: model không trả lời ngay, mà "nghĩ – làm – quan sát" cho đến khi có kết quả.*

Nhưng một model đơn lẻ thì chưa đủ để thành agent. Thứ biến model thành một hệ thống làm việc thực thụ chính là **Agent Harness** — toàn bộ cơ chế và thành phần bao quanh agent loop để hỗ trợ và kiểm soát quá trình hoạt động của agent: prompt/instructions, tools, tool execution, state/context, memory, middleware, checkpoint, permissions, retry, logging và các điều kiện kết thúc.

Hình minh họa tiếp theo tóm gọn ý tưởng này trong một công thức đáng nhớ: **agent = model + harness**, với model ở trung tâm và các thành phần như skills, tools, context, subagents, system prompt, memory xoay quanh.

![Agent = model + harness: skills, tools, context, subagents, system prompt, memory](langchain-agent-harness.png)
*Model là bộ não, harness là "cơ thể" giúp bộ não ấy hành động an toàn và hiệu quả.*

Và đó chính là chỗ **LangChain** bước vào. LangChain là một framework mã nguồn mở dùng để xây dựng các ứng dụng và hệ thống dựa trên mô hình ngôn ngữ lớn (LLM), cung cấp các thành phần và abstraction giúp ta kết hợp model, tools, dữ liệu, logic xử lý và xây dựng agent — thay vì phải tự tay dựng lại toàn bộ harness từ con số không.

### I.2. Models — Bộ não ra quyết định

Đã nói agent có bộ não, vậy bộ não ấy được "cắm" vào thế nào? **Model** là thành phần chịu trách nhiệm suy luận và ra quyết định trong agent. Nó tiếp nhận mục tiêu, instructions và context, rồi xác định bước tiếp theo: gọi tool, diễn giải kết quả từ tool, hay đưa ra câu trả lời cuối cùng.

Điểm hay của LangChain là bạn không bị trói buộc vào một nhà cung cấp nào. Một số model phổ biến được hỗ trợ:

| Nhà cung cấp | Model |
|---|---|
| OpenAI | GPT-5, GPT-4.1, GPT-4o |
| Anthropic | Claude Opus, Claude Sonnet, Claude Haiku |
| Google | Gemini |
| Meta | Llama |
| Mistral AI | Mistral, Mixtral |
| DeepSeek | DeepSeek |
| Qwen (Alibaba) | Qwen |

Dù chọn model nào, bạn sẽ gặp lại một nhóm tham số quen thuộc để "tinh chỉnh tính cách" và độ bền bỉ của nó:

| Tham số | Ý nghĩa |
|---|---|
| `model` | Tên hoặc định danh của model và nhà cung cấp. |
| `api_key` | Khóa API dùng để xác thực và truy cập model. |
| `temperature` | Điều chỉnh mức độ ngẫu nhiên/đa dạng của đầu ra. Giá trị cao cho đầu ra đa dạng hơn, giá trị thấp cho đầu ra ổn định và ít ngẫu nhiên hơn. |
| `max_tokens` | Giới hạn số token tối đa được sinh ra trong đầu ra. |
| `timeout` | Thời gian tối đa chờ model phản hồi trước khi yêu cầu bị xem là hết thời gian. |
| `max_retries` | Số lần tối đa hệ thống tự động thử lại khi gặp lỗi có thể retry. |

Nói vui thì `temperature` quyết định model "sáng tạo" hay "nghiêm túc", còn `timeout` và `max_retries` là tấm lưới an toàn khi mạng chập chờn hay provider quá tải.

### I.3. Messages — Ngôn ngữ chung giữa ứng dụng và model

Có bộ não rồi, nhưng ta "nói chuyện" với nó bằng gì? Câu trả lời là **Message** — đơn vị cơ bản để biểu diễn và truyền tải ngữ cảnh giữa ứng dụng và model trong LangChain. Mỗi message mang theo nội dung và metadata cần thiết để mô tả trạng thái của cuộc hội thoại.

Giải phẫu một message, ta thấy ba phần:

- **Role:** vai trò của message, như `system`, `user`, `assistant` hoặc `tool`.
- **Content:** nội dung thực tế — văn bản, hình ảnh, âm thanh, tài liệu hoặc dạng dữ liệu khác tùy khả năng của model.
- **Metadata:** thông tin bổ sung như message ID, thông tin phản hồi, token usage…

Vấn đề ở đây là mỗi provider lại có một định dạng riêng. LangChain giải quyết gọn gàng bằng một **chuẩn message thống nhất**, nhờ đó ứng dụng có thể đổi qua lại giữa nhiều model mà không phải viết lại cách biểu diễn message cho từng nhà cung cấp.

Trong chuẩn ấy có bốn loại message cơ bản, tương ứng bốn "vai diễn" trong một cuộc hội thoại:

- **System message:** đặt luật chơi — xác định cách model hoạt động, hành vi cần tuân thủ, cung cấp context hoặc instructions.
- **Human message:** input hoặc yêu cầu từ người dùng.
- **AI message:** output do model sinh ra, gồm nội dung trả lời, tool calls và metadata liên quan.
- **Tool message:** kết quả thực thi một tool call, được gửi lại cho model để xử lý tiếp.

Nếu nhìn lại sơ đồ agent loop ở trên, bạn sẽ thấy AI message chứa *action*, còn Tool message chính là *observation*.

### I.4. Tools — Đôi tay của agent

Một bộ não giỏi đến mấy mà không có tay chân thì cũng chỉ nói suông. **Tool** là một hàm thực hiện một tác vụ cụ thể với input và output được định nghĩa rõ ràng, giúp agent vươn ra thế giới bên ngoài: truy xuất dữ liệu thời gian thực, thực thi code, truy vấn cơ sở dữ liệu hay thực hiện các hành động bên ngoài.

Cách phân vai rất rạch ròi: **model quyết định** khi nào cần gọi tool và truyền tham số gì dựa trên conversation context; **hệ thống thực thi** tool và trả kết quả về để model tiếp tục suy luận.

Không phải tool nào cũng chỉ "hỏi gì đáp nấy". LangChain hỗ trợ nhiều dạng tool khác nhau:

- **Tool trả về thông tin:** truy vấn hoặc xử lý dữ liệu rồi trả kết quả về cho model.
- **Tool cập nhật state:** thay đổi dữ liệu trong state của agent.
- **Tool ghi dữ liệu runtime:** ghi thông tin vào stream hoặc các cơ chế logging/tracking khi đang thực thi.
- **Tool trả về command:** trả về một `Command` để yêu cầu runtime thực hiện thay đổi hoặc điều hướng tiếp theo trong quá trình chạy graph.
- **Tool sử dụng `ToolRuntime`:** nhận thêm dữ liệu và tài nguyên từ runtime như `state`, `context`, `store`… thay vì chỉ nhận các arguments do model cung cấp.

Hai dạng cuối là cầu nối thú vị: tool không chỉ là một hàm đơn thuần, mà có thể "nhìn thấy" và "điều khiển" chính môi trường agent đang chạy.

### I.5. Memory — Để agent không bị "não cá vàng"

Agent đã biết nghĩ và biết làm, nhưng nếu mỗi lượt hội thoại nó lại quên sạch những gì vừa nói thì trải nghiệm sẽ rất tệ. **Memory** là cơ chế giúp agent lưu giữ và sử dụng thông tin từ các tương tác trước, nhờ đó duy trì được context, tiếp thu feedback và thích ứng với nhu cầu, preferences của người dùng.

Hai khái niệm cần nắm:

- **Short-term memory:** giúp ứng dụng ghi nhớ các tương tác trước đó trong phạm vi một thread hoặc conversation.
- **Thread:** một chuỗi các interactions thuộc cùng một session hoặc conversation, dùng để tổ chức và duy trì context.

Nhưng nhớ nhiều chưa chắc đã tốt. Ngay cả khi model có context window lớn, một conversation quá dài vẫn có thể làm giảm chất lượng xử lý, tăng thời gian phản hồi và đội chi phí. Vì vậy, ứng dụng thường áp dụng các kỹ thuật **xóa, cắt giảm hoặc tóm tắt** thông tin cũ — giữ lại đúng phần cần thiết, bỏ đi những gì đã hết giá trị.

### I.6. Streaming — Đừng bắt người dùng chờ đợi

Agent có thể phải gọi nhiều tool, suy luận nhiều vòng trước khi có kết quả. Nếu người dùng phải nhìn màn hình trống suốt thời gian đó, họ sẽ nghĩ ứng dụng bị treo. **Streaming** giải quyết điều này: ứng dụng nhận và xử lý kết quả theo từng phần ngay khi chúng được tạo ra, thay vì đợi toàn bộ quá trình hoàn tất.

LangChain hỗ trợ streaming ở nhiều cấp độ:

- **Token/Message streaming:** nhận từng phần nội dung câu trả lời của model theo thời gian thực.
- **Tool message streaming:** theo dõi kết quả hoặc output sinh ra trong khi tool đang thực thi.
- **Event streaming:** theo dõi các sự kiện trong quá trình agent chạy — model bắt đầu/kết thúc, tool được gọi, tool trả kết quả, state được cập nhật.

Kết quả là độ trễ cảm nhận (*perceived latency*) giảm đáng kể, và ứng dụng có thể hiển thị hoặc xử lý kết quả ngay trong lúc agent vẫn đang làm việc.

### I.7. Structured Output — Khi đầu ra cần được máy đọc

Streaming phục vụ con người, nhưng nhiều khi người "đọc" kết quả lại là… một đoạn code khác. Lúc này văn bản tự do trở thành gánh nặng: ta phải parse, phải đoán, và dễ vỡ. **Structured Output** cho phép agent trả về dữ liệu theo một cấu trúc và định dạng xác định trước.

Nhờ vậy, ứng dụng dùng thẳng được kết quả mà không cần phân tích lại văn bản. Dữ liệu có thể được biểu diễn dưới dạng **JSON object**, **Pydantic model** hoặc **dataclass** — rất tiện để nối agent vào các pipeline xử lý phía sau.

### I.8. Human-in-the-Loop — Con người vẫn giữ quyền quyết định

Càng cho agent nhiều quyền, câu hỏi về kiểm soát càng trở nên quan trọng. Bạn có muốn agent tự ý xóa dữ liệu hay gửi email thay bạn mà không hỏi một câu? Chắc là không. **Human-in-the-Loop (HITL)** là cơ chế cho phép con người can thiệp vào quá trình thực thi của agent — đặc biệt với những hành động cần **phê duyệt, từ chối hoặc chỉnh sửa** trước khi thực hiện.

Với HITL, agent có thể tạm dừng execution, chờ quyết định từ con người, rồi tiếp tục dựa trên quyết định đó. Cơ chế này thường được dùng để kiểm soát các tool hoặc hành động có ảnh hưởng tới dữ liệu và hệ thống bên ngoài.

---

## II. LangGraph — Khi Agent cần một bản đồ

Đến đây ta đã có một agent biết nghĩ, biết làm, biết nhớ và biết xin phép. Nhưng các bài toán thực tế hiếm khi chỉ là một vòng lặp đơn giản: có những quy trình nhiều bước, nhiều nhánh rẽ, nhiều agent phối hợp, và cần dừng lại giữa chừng rồi chạy tiếp vào ngày mai. Đó là lúc **LangGraph** lên sân khấu.

**LangGraph** là thư viện hỗ trợ xây dựng agent, workflow và hệ thống multi-agent, cung cấp cơ chế để quản lý quá trình thực thi, trạng thái và luồng xử lý của ứng dụng. Với LangGraph, ta có thể dựng những hệ thống nhiều bước xử lý, nhiều agent phối hợp, có khả năng ghi nhớ trạng thái, tạm dừng và tiếp tục thực thi.

### II.1. State — "Trí nhớ làm việc" của workflow

Mọi thứ trong LangGraph xoay quanh **State** — tập hợp dữ liệu mô tả trạng thái hiện tại của một workflow hoặc agent tại một thời điểm trong quá trình thực thi. State được các node đọc và cập nhật khi workflow chạy, giúp các bước phía sau biết chính xác hệ thống đang ở đâu và đang có dữ liệu gì.

Có thể hình dung state như một tờ biên bản chung được chuyền tay qua từng trạm: trạm nào cũng đọc, ghi thêm phần của mình, rồi chuyển tiếp.

### II.2. Nodes và Edges — Các trạm và những con đường

Vậy ai đọc và ghi vào tờ biên bản ấy, và nó được chuyền đi theo lối nào? Đó là việc của node và edge:

- **Node:** một đơn vị xử lý trong graph, thực hiện một tác vụ cụ thể như gọi model, thực thi tool hoặc xử lý dữ liệu. Node có thể đọc và cập nhật state.
- **Edge:** xác định luồng chuyển tiếp giữa các node — node nào sẽ chạy tiếp theo.
- **Conditional Edge:** edge có điều kiện, chọn node tiếp theo dựa trên state hoặc kết quả xử lý hiện tại.

Ghép lại, một workflow trong LangGraph chính là một **graph**: các node làm việc, các edge vạch đường đi theo thứ tự hoặc theo điều kiện, còn state được đọc và cập nhật liên tục cho tới khi workflow hoàn thành. Thực ra vòng lặp agent ở phần I.1 cũng chỉ là một graph đặc biệt: node model, node tools, và một conditional edge quyết định "gọi tool tiếp hay trả kết quả".

### II.3. Memory — Lưu lại để đi tiếp

Workflow chạy được rồi, nhưng nếu tiến trình bị ngắt giữa chừng, hay người dùng quay lại sau một tuần thì sao? LangGraph giải bài toán này bằng hai mảnh ghép:

- **Checkpoint:** lưu lại state của graph tại các thời điểm trong quá trình thực thi, giúp duy trì trạng thái giữa các lần chạy, tiếp tục từ trạng thái trước đó và là nền móng cho các cơ chế như Human-in-the-Loop.
- **Store:** lưu trữ dữ liệu lâu dài **bên ngoài** state của một lần thực thi, cho phép lưu và truy xuất thông tin giữa các thread hoặc giữa những lần chạy khác nhau.

Trên nền hai mảnh ghép đó, **Memory** trong LangGraph được xây dựng để hệ thống duy trì thông tin cần thiết — cả trong một cuộc tương tác lẫn xuyên suốt nhiều lần thực thi. Nói ngắn gọn: checkpoint nhớ "đang làm dở đến đâu", store nhớ "những gì cần mang theo lâu dài".

### II.4. Interrupt — Nút "tạm dừng" có chủ đích

Nhờ có checkpoint, LangGraph làm được một việc rất đáng giá: dừng lại một cách an toàn.

- **Interrupt:** cho phép tạm dừng graph tại một thời điểm cụ thể và chờ dữ liệu hoặc quyết định từ bên ngoài. Khi nhận được thứ cần thiết, graph tiếp tục chạy từ trạng thái đã lưu.
- **Human-in-the-Loop (HITL):** dùng chính `interrupt` để con người can thiệp vào quá trình thực thi — xác nhận, từ chối hoặc chỉnh sửa một hành động trước khi graph đi tiếp.

Đây là lúc ta thấy LangChain và LangGraph khớp nối với nhau: cơ chế HITL ở phần I.8 trở nên khả thi chính nhờ bộ đôi checkpoint + interrupt bên dưới.

### II.5. Năm bước để xây dựng một Workflow

Đã nắm đủ các khái niệm, giờ là lúc gom lại thành một quy trình thực hành. Khi bắt tay xây dựng workflow với LangGraph, có thể đi theo 5 bước:

1. **Chia nhỏ Workflow thành các bước xử lý riêng biệt** — xác định các bước cần thực hiện để hoàn thành toàn bộ nhiệm vụ.
2. **Xác định nhiệm vụ và công cụ cho từng bước** — mỗi bước làm gì, cần model, tool hay logic xử lý nào.
3. **Thiết kế State** — xác định dữ liệu cần lưu trữ và cập nhật trong suốt quá trình thực thi.
4. **Thiết kế các Node** — xây dựng node cho từng bước, quy định cách mỗi node đọc, xử lý và cập nhật State.
5. **Kết nối các Node bằng Edge** — vạch luồng thực thi, gồm cả chuyển tiếp tuần tự lẫn các điều kiện quyết định node tiếp theo.

Để ý thứ tự: ta nghĩ về **bài toán** trước, rồi mới đến **dữ liệu** (state), sau cùng mới là **code** (node, edge). Thiết kế state cẩn thận ngay từ đầu sẽ giúp các bước sau nhẹ nhàng hơn rất nhiều.

---

## III. Thực hành

Toàn bộ code minh họa cho các khái niệm trong bài nằm ở repo [**XTcode3101/DemoLangchain**](https://github.com/XTcode3101/study-langchain), gồm hai notebook:

- [`DemoLangChain.ipynb`](https://github.com/XTcode3101/DemoLangchain/blob/main/DemoLangChain.ipynb): Model, Agent, Tool, Memory, Streaming, Structured Output, Human-in-the-loop.
- [`DemoLangGraph.ipynb`](https://github.com/XTcode3101/DemoLangchain/blob/main/DemoLangGraph.ipynb): State/Node/Edge, Conditional Edge, ToolNode, Checkpoint, Store, Interrupt, Streaming.

---

## Lời kết

Nhìn lại cả hành trình, bức tranh khá rõ ràng:

- **Agent = model + harness:** model là bộ não suy luận, còn harness (tools, memory, context, permissions…) mới biến nó thành một hệ thống làm việc thực thụ.
- **LangChain** cung cấp các khối lắp ráp chuẩn hóa — models, messages, tools, memory, streaming, structured output, HITL — để dựng agent nhanh mà không bị khóa vào một provider.
- **LangGraph** đưa agent lên tầm workflow: state, node, edge giúp mô hình hóa quy trình phức tạp; checkpoint, store và interrupt giúp hệ thống bền bỉ, có thể dừng – chờ – chạy tiếp.
- Khi xây workflow, hãy bắt đầu từ việc **chia nhỏ bài toán và thiết kế state**, rồi mới viết node và nối edge.

Nếu bài toán của bạn chỉ là một agent gọi vài tool, LangChain là đủ. Còn khi cần nhiều bước, nhiều nhánh, nhiều agent hay cần con người phê duyệt giữa chừng, LangGraph sẽ là người bạn đồng hành đáng tin cậy.

Cảm ơn anh em đã đọc đến đây! Còn bạn thì sao — bạn đang dùng LangChain/LangGraph cho bài toán nào, và đã gặp "cú vấp" nào khi thiết kế state hay xử lý memory? Cùng chia sẻ nhé!

---

## Tài liệu tham khảo

- [LangChain Docs](https://docs.langchain.com/)
- [LangChain overview](https://docs.langchain.com/oss/python/langchain/overview)
- [LangGraph overview](https://docs.langchain.com/oss/python/langgraph/overview)
