# 🔥 Mô Phỏng Sơ Tán Khẩn Cấp Khi Hỏa Hoạn (Fire Evacuation Simulation)

> **Đồ án môn học:** Nhập môn Mô phỏng (CT189) — Trường Công nghệ Thông tin & Truyền thông, Đại học Cần Thơ (CTU).  
> **Nền tảng phát triển:** [GAMA Platform](https://gama-platform.org/) (Ngôn ngữ GAML — Agent-Based Modeling).  
> **Cơ chế ra quyết định:** Hệ thống Điểm Tiện ích Ma trận (Utility Matrix System) & Hành vi nổi trội (Emergent Behavior).

---

<p align="center">
  <img src="docs/images/demo_simulation.gif" alt="Demo Mô phỏng Sơ tán Hỏa hoạn" width="900">
  <br>
  <em>🎬 <strong>Hình 1:</strong> Kịch bản Chuẩn (40 người) trong GAMA, từ lúc lửa bắt đầu lan đến khi người dân sơ tán và lực lượng cứu hộ vào tòa nhà.</em>
</p>

---

## 📌 1. Giới Thiệu Đề Tài & Mục Tiêu Mô Phỏng

Trong các vụ hỏa hoạn tại tòa nhà văn phòng, việc thoát hiểm của đám đông thường diễn ra vô cùng hỗn loạn do:
1. **Tâm lý hoảng loạn đám đông:** Mất phương hướng, dẫm đạp, chen lấn làm nghẽn lối ra.
2. **Phòng họp kín cách âm & Không có còi báo cháy:** Người trong phòng không hay biết sự cố ở bếp, bị mất thời gian vàng để sơ tán.
3. **Môi trường biến đổi khốc liệt:** Khói độc cuộn nhanh theo hành lang làm suy giảm tầm nhìn và thể lực.
4. **Bài toán phối hợp cứu hộ:** Phân chia nhiệm vụ chuyên biệt giữa **Lính dập lửa (Firefighter)** và **Nhân viên cứu nạn dẫn đường (Rescuer)**.

Mô hình được xây dựng trên mặt sàn văn phòng **$50 \times 50$ ô**, bao gồm:
- **4 phòng họp** ở cạnh trên (phòng kín, cách âm).
- **Khu làm việc chung** ở trung tâm (nhiều bàn ghế là chướng ngại vật).
- **Khu vực bếp / Pantry** ở góc dưới bên trái — **nơi bắt đầu phát hỏa**.
- **Kho lưu trữ & phòng nghỉ** ở góc dưới bên phải.
- **2 cửa thoát hiểm** bố trí ở hai đầu hành lang chính (trái và phải).

<p align="center">
  <img src="docs/images/map_layout.png" alt="Mặt bằng văn phòng khi bắt đầu mô phỏng" width="500">
  <br>
  <em>🗺️ <strong>Hình 2:</strong> Mặt bằng văn phòng 50×50 ô ở chu kỳ 0 của kịch bản Chuẩn.</em>
</p>

---

## 👥 2. Hệ Sinh Thái Đa Tác Tử (Multi-Agent Ecosystem)

| Tác tử | Số lượng ban đầu | Vị trí xuất phát | Vai trò chính & Nhiệm vụ chuyên biệt |
| :--- | :---: | :--- | :--- |
| **Evacuee** (Người dân) | 40 (tùy chỉnh $20 - 200$) | Trong các phòng (Khu làm việc, phòng họp, bếp, kho) | Tự đánh giá mức độ nguy hiểm, né lửa, hoảng loạn, tìm cửa thoát hoặc gộp nhóm bầy đàn. |
| **Firefighter** (Lính cứu hỏa) | 2 (tùy chỉnh $1 - 5$) | Ngoài tòa nhà (`is_outside`) | Tiến vào dập ổ lửa cản đường, khống chế khói độc, rút lui ra ngoài sân nạp nước khi cạn bình hoặc kiệt sức. |
| **Rescuer** (Cứu nạn) | 1 (tùy chỉnh $1 - 4$) | Ngoài tòa nhà (`is_outside`) | Rà soát tìm nạn nhân, phát tỏa hào quang trấn an hạ hoảng loạn và dẫn đường an toàn ra cửa thoát hiểm. |
| **Fire** (Ngọn lửa) | 2 (tùy chỉnh $1 - 5$) | Khu bếp (`is_kitchen`) | Lan truyền ngẫu nhiên sang các ô sàn lân cận, đốt cháy oxy, phát tán khói độc và gây sát thương thể lực. |
| **floor_cell** (Ô lưới sàn) | $50 \times 50 = 2500$ | Trọng số môi trường | Lưu trữ các cờ trạng thái (`is_floor`, `is_wall`, `is_exit`, `is_fire`, `is_outside`) và nồng độ khói (`smoke_density`). |

---

## 🧠 3. Ma Trận Điểm Tiện Ích (Utility AI System)

Toàn bộ các tác tử trong mô phỏng hoạt động theo cơ chế **Trí tuệ Nhân tạo Tiện ích (Utility-Based AI)**. Mỗi cycle, tác tử quét môi trường, tính toán điểm số cho từng hành vi khả dĩ và chọn hành động có điểm cao nhất.

### 🏃 3.1. Ma trận Utility cho Người dân (Evacuee)

Thứ tự hòa điểm (Tie-Break): 🥇 **`FLEE_FIRE`** $>$ 🥈 **`EVACUATE`** $>$ 🥉 **`FOLLOW_LEADER`** $>$ 🎗️ **`FLOCK`**

| Hành vi | Yếu tố đánh giá | Điều kiện kích hoạt (GAML) | Điểm số ($Utility$) |
| :--- | :--- | :--- | :---: |
| **`FLEE_FIRE`**<br>(Né ngọn lửa) | Lửa trong tầm nhìn $\le 5$ ô<br>Lửa đe dọa sát sườn $\le 2$ ô<br>Thể lực suy yếu | `dist_fire <= 5.0`<br>`dist_fire <= 2.0` (Ưu tiên khẩn cấp)<br>`stamina < 40.0` | $+50.0$<br>$+50.0$<br>$+30.0$<br>**(Max: 130)** |
| **`EVACUATE`**<br>(Thoát hiểm) | Thấy lối thoát hiểm<br>Ở sát cửa thoát hiểm $\le 2$ ô<br>Sắp kiệt sức cần ra gấp<br>Ngửi thấy khói trong phòng/hành lang | `can_see_exit` (`dist_exit < vision`)<br>`dist_exit <= 2.0`<br>`stamina < 20.0`<br>`panic_level >= 25.0` (Bất an muốn thoát) | $+60.0$<br>$+40.0$<br>$+40.0$<br>$+55.0$<br>**(Max: 140)** |
| **`FOLLOW_LEADER`**<br>(Bám cứu hộ) | Nhân viên cứu nạn (`Rescuer`) đã vào nhà<br>Chưa nhìn thấy lối thoát hiểm<br>Tâm lý hoảng loạn cao | `dist_rescuer <= 8.0`<br>`!can_see_exit`<br>`panic_level > 70.0` | $+50.0$<br>$+30.0$<br>$+30.0$<br>**(Max: 110)** |
| **`FLOCK`**<br>(Bầy đàn dồn cụm) | Chưa thấy cửa & có $\ge 3$ người quanh mình<br>Hoảng loạn cao & không bị lửa sát sườn | `!can_see_exit and nearby_count >= 3`<br>`nearby_count >= 1 and panic > 50 and dist_fire > 5` | $+40.0$<br>$+20.0$<br>**(Max: 60)** |

> [!IMPORTANT]
> **Quy tắc An toàn Phân vai:** Người dân **CHỈ BÁM THEO `Rescuer`**, tuyệt đối không bám theo `Firefighter` vì lính cứu hỏa đang lao vào tâm gốc lửa ở bếp để dập cháy.

---

### 🚒 3.2. Ma trận Utility cho Lính cứu hỏa (Firefighter)

Thứ tự hòa điểm (Tie-Break): 🥇 **`EXTINGUISH`** $>$ 🥈 **`MOVE_TO_FIRE`** $>$ 🎗️ **`WANDER`**

| Hành vi | Yếu tố đánh giá | Điều kiện kích hoạt (GAML) | Điểm số ($Utility$) |
| :--- | :--- | :--- | :---: |
| **`EXTINGUISH`**<br>(Dập lửa tại chỗ) | Ngay cạnh ngọn lửa ($\le 1.5$ ô, không cản tường)<br>Lửa cường độ cao ($> 50$)<br>Lửa đang chặn lối thoát hiểm | `dist_fire <= 1.5 and water_supply > 0`<br>`fire.intensity > 50.0`<br>`fire_near_exit <= 3.0` | $+70.0$<br>$+30.0$<br>$+40.0$<br>**(Max: 140)** |
| **`MOVE_TO_FIRE`**<br>(Tiến về đám cháy) | Còn nước, có lửa trong nhà nhưng cách xa $> 1.5$ ô<br>Ngọn lửa có cường độ cao | `water_supply > 0 and dist_fire > 1.5`<br>`fire.intensity > 50.0` | $+50.0$<br>$+20.0$<br>**(Max: 70)** |
| **`WANDER`**<br>(Rút lui hồi phục) | Hết nước bình chứa (`water_supply <= 0`)<br>Kiệt sức / bỏng nhiệt nặng (`stamina < 25.0`)<br>Đã dập tắt sạch toàn bộ các ổ lửa | `water_supply <= 0.0`<br>`stamina < 25.0` (Ưu tiên sinh tồn)<br>`empty(Fire)` | $+100.0$<br>$+100.0$<br>$+30.0$<br>**(Max: 100)** |

> [!TIP]
> **Cơ chế Hồi phục & Chống dao động ngưỡng (Hysteresis):**  
> Khi `stamina < 25.0` hoặc `water_supply <= 0`, lính cứu hỏa kích hoạt cờ `is_recovering <- true` và rút lui ra ngoài sân (`is_outside`). Tại sân, lính được sơ cứu `+2.0 stamina/cycle` và tiếp nước trong 20 cycle. Tác tử **chỉ quay lại tòa nhà khi $stamina \ge 80.0$ và đã nạp đầy bình nước**, loại bỏ hoàn toàn hiện tượng co giật/nhảy múa ở cửa thoát hiểm.

---

### 🛡️ 3.3. Ma trận Utility cho Nhân viên Cứu nạn (Rescuer)

Thứ tự hòa điểm (Tie-Break): 🥇 **`GUIDE`** $>$ 🎗️ **`WANDER`**

| Hành vi | Yếu tố đánh giá | Điều kiện kích hoạt (GAML) | Điểm số ($Utility$) |
| :--- | :--- | :--- | :---: |
| **`GUIDE`**<br>(Dẫn đường nạn nhân) | Phát hiện người dân chưa thoát trong tòa nhà<br>Nạn nhân hoảng loạn cao ($> 50$)<br>Nạn nhân hoảng loạn cực độ ($> 80$) | `not empty(target_evacuees)`<br>`nearest_evacuee.panic_level > 50.0`<br>`nearest_evacuee.panic_level > 80.0` | $+60.0$<br>$+30.0$<br>$+40.0$<br>**(Max: 130)** |
| **`WANDER`**<br>(Rút lui bảo toàn) | Đang kiệt sức nguy kịch (`stamina < 25.0`)<br>Không còn ai kẹt trong tòa nhà | `stamina < 25.0` (Bảo toàn lực lượng)<br>`empty(target_evacuees)` | $+100.0$<br>$+30.0$<br>**(Max: 100)** |

---

## ✨ 4. Các Hành Vi Nổi Trội & Cơ Chế Mô Phỏng Nâng Cao

### 🚪 4.1. Hiện tượng Nghẽn Cổ Chai (Bottleneck Congestion)
Khi hàng chục người dân dồn về 2 cửa thoát hiểm, mật độ đám đông tăng vọt kích hoạt cơ chế giảm tốc độ:

```math
v_{\text{di chuyển}} = v_{\text{gốc}} \times \max\left(0.4, 1.0 - (n \times 0.15)\right)
```

Trong đó, `n` là số người sơ tán khác ở gần tác tử. Khi chen lấn, vận tốc có thể giảm tối đa 60%.

Sau khi thực hiện hành vi đã chọn, mỗi người đang hoạt động áp dụng lực tách (`apply_separation`) tối đa hai lượt. Tác tử tự dịch ra xa những người chưa thoát trong phạm vi 2,10 đơn vị mô hình. Vị trí mới chỉ được chấp nhận nếu thuộc ô sàn, không có tường hoặc lửa. Cơ chế này giảm chồng lấn khi nhiều người cùng tiến về cửa.

<p align="center">
  <img src="docs/images/bottleneck_demo.gif" alt="Hiện tượng nghẽn cổ chai tại cửa thoát hiểm" width="700">
  <br>
  <em>⚠️ <strong>Hình 3:</strong> Người sơ tán dồn về hai lối thoát hiểm trong kịch bản Hoảng loạn cực độ (100 người).</em>
</p>

---

### 🟣 4.2. Cơ chế Bầy Đàn & Đồng Bộ Thoát Hiểm (Flocking Dynamic)
Những người chưa nhìn thấy lối ra tự động tính **trọng tâm cụm người xung quanh** bằng hàm `mean()` và cùng đồng bộ tốc độ di chuyển `sync_speed`. Khi di chuyển trên hành lang, nhóm đồng thuận chọn chung một cửa thoát hiểm `group_exit` gần trọng tâm nhất để đoàn người không bị xé lẻ.

---

### 🪟 4.3. Cơ Chế Phòng Kín Cách Âm & Nhận Thức Mùi Khói
- Ban đầu, nhân viên ở 4 phòng họp phía trên hoàn toàn không biết có cháy ở bếp (`IDLE`).
- Khói khuếch tán hai bước mỗi chu kỳ theo `smoke_spread_rate` (mặc định 0,65). Khi nồng độ khói ở ô đang đứng vượt 0,05, tác tử tăng thêm 0,5 điểm hoảng loạn trong chu kỳ đó. Khi nồng độ vượt 0,25, tác tử mất lượng thể lực bằng `smoke_density * smoke_damage_rate`.
- Phản xạ sinh tồn kích hoạt: người dân mở cửa chạy ra hành lang chính và tiếp tục sơ tán ra cửa, thể hiện rõ hệ lụy của việc thiếu hệ thống còi báo cháy tự động.

<p align="center">
  <img src="docs/images/smoke_and_panic.png" alt="Khói lan truyền và Vòng hào quang Panic" width="700">
  <br>
  <em>💨 <strong>Hình 4:</strong> Khói lan từ bếp ra hành lang và vào phòng họp ở chu kỳ 20 của kịch bản Cháy lớn &amp; Khói độc. Viền màu quanh tác tử thể hiện mức hoảng loạn.</em>
</p>

---

## 🎛️ 5. Thử Nghiệm Tham Số Giao Diện (What-If Scenarios)

### Chọn nhanh kịch bản

Trong bảng tham số GAMA, mở **Chọn nhanh Kịch bản** và chọn một cấu hình ở ô **Kịch bản mô phỏng**. Sau khi đổi kịch bản, bấm **Reload Experiment** (`Ctrl+R`) để khởi tạo lại lượt chạy với số người và các giá trị mới.

<p align="center">
  <img src="docs/images/scenario_selector.png" alt="Danh sách sáu lựa chọn kịch bản trong GAMA" width="439">
  <br>
  <em><strong>Hình 5.</strong> Danh sách kịch bản trong bảng tham số của GAMA.</em>
</p>

| Kịch bản | Người sơ tán | Trễ cứu hộ (chu kỳ) | Tốc độ lan lửa | Tốc độ lan khói | Tăng hoảng loạn cơ bản | Hệ số sát thương khói | Sát thương lửa (dân / cứu hộ) |
| :--- | ---: | ---: | ---: | ---: | ---: | ---: | :---: |
| Chuẩn | 40 | 15 | 0,05 | 0,65 | 0,5 | 1,0 | 5 / 3 |
| Cháy lớn & Khói độc | 100 | 20 | 0,11 | 0,90 | 1,0 | 2,2 | 10 / 4 |
| Hoảng loạn cực độ | 100 | 15 | 0,06 | 0,70 | 2,5 | 2,4 | 5 / 3 |
| Thờ ơ / Chủ quan | 100 | 15 | 0,06 | 0,75 | 0,1 | 1,6 | 5 / 3 |
| Cứu hộ tới trễ | 100 | 45 | 0,06 | 0,70 | 0,5 | 1,2 | 5 / 3 |

### Tùy chỉnh tham số

Chọn **6. Tùy chỉnh (Thủ công)** để giữ các giá trị hiện tại và chỉnh từng tham số trước khi nạp lại experiment.

| Tên tham số UI | Biến GAML | Khoảng giá trị | Ý nghĩa thực nghiệm |
| :--- | :--- | :---: | :--- |
| **Số người sơ tán (Evacuees)** | `nb_evacuees` | $20 - 200$ | Kiểm thử tải nặng (Stress-test mật độ người từ thưa thớt đến chen lấn dữ dội). |
| **Độ trễ cứu hộ (Dispatch Delay)** | `rescue_dispatch_delay` | $0 - 60$ cycle (mặc định $15$) | Mô phỏng thời gian chờ lực lượng 114 có mặt; lúc này dân phải hoàn toàn tự lực thoát hiểm. |
| **Tốc độ lan lửa (Spread Rate)** | `fire_spread_rate` | $0.02 - 0.12$ | Đánh giá khả năng sống sót khi hỏa hoạn cháy âm ỉ (2%) so với bùng phát dữ dội (12%). |
| **Số lính cứu hỏa** | `nb_firefighters` | $1 - 5$ | Đánh giá hiệu quả dập lửa và mở hành lang an toàn. |
| **Số nhân viên cứu nạn** | `nb_rescuers` | $1 - 4$ | Đánh giá khả năng trấn an và dẫn đường. |
| **Số ổ lửa ban đầu** | `nb_initial_fires` | $1 - 5$ | Thay đổi số ổ lửa được tạo khi bắt đầu. |
| **Tốc độ lan khói** | `smoke_spread_rate` | $0.1 - 1.0$ | Điều chỉnh tốc độ khuếch tán khói. |
| **Tốc độ tăng hoảng loạn** | `panic_rate` | $0.1 - 3.0$ | Điều chỉnh mức tăng hoảng loạn cơ bản mỗi chu kỳ. |
| **Hệ số sát thương ngạt khói** | `smoke_damage_rate` | $0.0 - 3.0$ | Điều chỉnh mức mất thể lực khi đứng trong khói đặc. |
| **Sát thương lửa cho người dân** | `fire_damage_evacuee` | $1.0 - 15.0$ | Điều chỉnh mức mất thể lực do lửa của người sơ tán. |
| **Sát thương lửa cho cứu hộ** | `fire_damage_worker` | $0.5 - 10.0$ | Điều chỉnh mức mất thể lực do lửa của lực lượng cứu hộ. |

<p align="center">
  <img src="docs/images/realtime_charts.png" alt="Biểu đồ thống kê kịch bản cháy lớn ở chu kỳ 46" width="527">
  <br>
  <em>📊 <strong>Hình 6.</strong> Biểu đồ ở chu kỳ 46 của kịch bản Cháy lớn &amp; Khói độc, với số người thoát thành công, tử vong, đang hoảng loạn và số đám lửa còn lại.</em>
</p>

---

## 🚀 6. Hướng Dẫn Cài Đặt & Chạy Mô Phỏng

### Yêu cầu môi trường:
* **Hệ điều hành:** Windows / macOS / Linux.
* **Java Runtime:** Java 17+ 64-bit.
* **Nền tảng mô phỏng:** [GAMA Platform phiên bản 1.9.x hoặc mới hơn](https://gama-platform.org/download).

### Các bước thực hiện:
1. **Clone repository về máy:**
   ```bash
   git clone https://github.com/KimgionDev/fire-evac-sim.git
   ```
2. **Mở GAMA Platform:**
   - Chọn thư mục Workspace bất kỳ để khởi động GAMA.
   - Chọn menu **`File` $\rightarrow$ `Import...` $\rightarrow$ `GAMA` $\rightarrow$ `Existing GAML Project into Workspace`**.
   - Trỏ đường dẫn đến thư mục `fire-evac-sim` vừa clone.
3. **Chạy mô phỏng:**
   - Mở file `models/main.gaml`.
   - Tại thanh công cụ điều khiển phía trên, chọn experiment **`FireEvacuation`**.
   - Chọn kịch bản trong bảng tham số. Nếu đổi cấu hình, bấm **Reload Experiment** (`Ctrl+R`) trước khi chạy.
   - Bấm nút **Run** (biểu tượng mũi tên xanh) để bắt đầu mô phỏng.
   - Sử dụng thanh trượt tốc độ hoặc bấm **Pause/Step** để quan sát từng bước di chuyển của các tác tử.
