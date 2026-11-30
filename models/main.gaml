/**
 * Model: FireEvacuationSimulation
 * Description: Mô phỏng sơ tán khẩn cấp khi hỏa hoạn (Fire Evacuation Simulation)
 * Project: CT189 - Nhập môn Mô phỏng (Đại học Cần Thơ)
 */
model FireEvacuationSimulation

// ============ GLOBAL ============
global {
// Kích thước bản đồ (50x50 ô)
	int grid_width <- 50;
	int grid_height <- 50;

	// Chọn nhanh kịch bản mô phỏng (Select Box)
	string scenario_mode <- "1. Chuẩn (40 người)";

	// Số lượng tác tử
	int nb_evacuees <- 40;
	int nb_firefighters <- 2;
	int nb_rescuers <- 1;
	int nb_initial_fires <- 2;
	float fire_spread_rate <- 0.05; // Tỉ lệ lan lửa mỗi cycle (mặc định 5%)
	float smoke_spread_rate <- 0.65; // Tốc độ khuếch tán khói mỗi bước (mặc định 0.65)
	int rescue_dispatch_delay <- 15; // Độ trễ phản ứng cứu hộ (mặc định 15 cycle chờ 114 tới)

	// Tham số tinh chỉnh sinh tồn & tâm lý (mỗi cycle)
	float panic_rate <- 0.5;          // Tốc độ tăng hoảng loạn cơ bản mỗi cycle
	float smoke_damage_rate <- 1.0;   // Hệ số sát thương ngạt khói (nhân với smoke_density)
	float fire_damage_evacuee <- 5.0; // Sát thương lửa lên người dân (bán kính 1.5 ô)
	float fire_damage_worker <- 3.0;  // Sát thương lửa lên cứu hộ (bán kính 1.5 ô)

	// Chỉ số toàn cục cho chart
	int nb_escaped <- 0;
	int nb_dead <- 0;
	int nb_panic <- 0;

	graph room_graph;
	list<floor_cell> exit_cells;

	action apply_scenario {
		if (scenario_mode = "1. Chuẩn (40 người)") {
			nb_evacuees           <- 40;
			rescue_dispatch_delay <- 15;
			fire_spread_rate      <- 0.05;
			smoke_spread_rate     <- 0.65;
			panic_rate            <- 0.5;
			smoke_damage_rate     <- 1.0;
			fire_damage_evacuee   <- 5.0;
			fire_damage_worker    <- 3.0;
		} else if (scenario_mode = "2. Cháy lớn & Khói độc") {
			nb_evacuees           <- 100;
			rescue_dispatch_delay <- 20;
			fire_spread_rate      <- 0.11;
			smoke_spread_rate     <- 0.90;
			panic_rate            <- 1.0;
			smoke_damage_rate     <- 2.2;
			fire_damage_evacuee   <- 10.0;
			fire_damage_worker    <- 4.0;
		} else if (scenario_mode = "3. Hoảng loạn cực độ") {
			nb_evacuees           <- 100;
			rescue_dispatch_delay <- 15;
			fire_spread_rate      <- 0.06;
			smoke_spread_rate     <- 0.70;
			panic_rate            <- 2.5;
			smoke_damage_rate     <- 2.4;
			fire_damage_evacuee   <- 5.0;
			fire_damage_worker    <- 3.0;
		} else if (scenario_mode = "4. Thờ ơ / Chủ quan") {
			nb_evacuees           <- 100;
			rescue_dispatch_delay <- 15;
			fire_spread_rate      <- 0.06;
			smoke_spread_rate     <- 0.75;
			panic_rate            <- 0.1;
			smoke_damage_rate     <- 1.6;
			fire_damage_evacuee   <- 5.0;
			fire_damage_worker    <- 3.0;
		} else if (scenario_mode = "5. Cứu hộ tới trễ (Delay 45)") {
			nb_evacuees           <- 100;
			rescue_dispatch_delay <- 45;
			fire_spread_rate      <- 0.06;
			smoke_spread_rate     <- 0.70;
			panic_rate            <- 0.5;
			smoke_damage_rate     <- 1.2;
			fire_damage_evacuee   <- 5.0;
			fire_damage_worker    <- 3.0;
		}
	}

	init {
		// 0. Áp dụng thông số theo kịch bản đã chọn (nếu không phải Tùy chỉnh)
		do apply_scenario;

		// 1. Dựng bản đồ văn phòng (tường, sàn, cửa thoát, bàn ghế, bếp, kho)
		do setup_map;

		// 2. Tạo lửa tại bếp và lực lượng cứu hộ bên ngoài
		do setup_fire_and_rescuers;

		// 3. Phân bổ spawn Evacuee theo diện tích phòng & khoảng cách tới bếp
		// Tính toán số lượng tác tử theo tỉ lệ tổng nb_evacuees
		int nb_office <- int(nb_evacuees * 0.50);
		int nb_meeting <- int(nb_evacuees * 0.30);
		int nb_kitchen <- max(1, int(nb_evacuees * 0.08));
		int nb_storage <- max(1, nb_evacuees - nb_office - nb_meeting - nb_kitchen);

		// A. Khu làm việc chung ở giữa (50% người, panic vừa 10.0 - 20.0)
		list<floor_cell> office_cells <- floor_cell where (each.is_room and not each.is_kitchen and not each.is_wall and (each.grid_y >= 19 and each.grid_y <= 33));
		create Evacuee number: nb_office {
		    location <- any_location_in(one_of(office_cells));
		    panic_level <- rnd(10.0, 20.0);
		}
		
		// B. 4 Phòng họp cạnh trên (30% người, xa lửa nhất, panic thấp 0.0 - 5.0)
		list<floor_cell> meeting_cells <- floor_cell where (each.is_room and not each.is_wall and (each.grid_y >= 4 and each.grid_y <= 14));
		create Evacuee number: nb_meeting {
		    location <- any_location_in(one_of(meeting_cells));
		    panic_level <- rnd(0.0, 5.0);
		}
		
		// C. Bếp / Pantry (~8% người, sát nguồn lửa, panic cao 40.0 - 50.0)
		list<floor_cell> kitchen_spawn <- floor_cell where (each.is_kitchen and not each.is_wall and not each.is_fire);
		create Evacuee number: nb_kitchen {
		    location <- any_location_in(one_of(kitchen_spawn));
		    panic_level <- rnd(40.0, 50.0);
		}
		
		// D. Kho / Nghỉ góc dưới phải (phần còn lại, cự ly trung bình, panic 5.0 - 15.0)
		list<floor_cell> storage_cells <- floor_cell where (each.is_room and not each.is_kitchen and not each.is_wall and (each.grid_y >= 36 and each.grid_x >= 26));
		create Evacuee number: nb_storage {
		    location <- any_location_in(one_of(storage_cells));
		    panic_level <- rnd(5.0, 15.0);
		}

	}

	action setup_map {
		ask floor_cell {
			int gx <- self.grid_x;
			int gy <- self.grid_y;

			// 1. Bên ngoài tòa nhà — vành đai 3 ô
			if (gx < 3 or gx > 46 or gy < 3 or gy > 46) {
				is_outside <- true;
				is_floor <- true;
				is_wall <- false;
				base_color <- rgb(235, 235, 235);
				color <- base_color;
			}
			// 2. Tường bao ngoài & Cửa thoát hiểm
			else if (gx = 3 or gx = 46 or gy = 3 or gy = 46) {
				if ((gx = 3 or gx = 46) and (gy >= 16 and gy <= 18)) {
				// Cửa thoát hiểm — 2 cửa ở 2 đầu hành lang, mỗi cửa rộng 3 ô
					is_exit <- true;
					is_floor <- true;
					is_wall <- false;
					base_color <- rgb(46, 204, 113);
					color <- base_color;
				} else {
					is_wall <- true;
					is_floor <- false;
					base_color <- rgb(60, 60, 60);
					color <- base_color;
				}

			}
			// 3. Bên trong tòa nhà
			else {
			// --- A. 4 Phòng họp cạnh trên (gy 4..14) ---
				if (gy >= 4 and gy <= 14) {
					if (gx = 14 or gx = 25 or gx = 35) {
					// Tường ngăn giữa 4 phòng
						is_wall <- true;
						is_floor <- false;
						base_color <- rgb(80, 80, 80);
						color <- base_color;
					} else if ((gy >= 7 and gy <= 10) and ((gx >= 7 and gx <= 10) or (gx >= 18 and gx <= 21) or (gx >= 29 and gx <= 31) or (gx >= 39 and gx <= 42))) {
					// Bàn họp (vật cản)
						is_wall <- true;
						is_floor <- false;
						base_color <- rgb(130, 110, 90);
						color <- base_color;
					} else {
						is_room <- true;
						is_floor <- true;
						base_color <- rgb(230, 240, 255);
						color <- base_color;
					}

				}
				// --- B. Vách ngăn phòng họp – hành lang (gy = 15) ---
				else if (gy = 15) {
					if ((gx >= 8 and gx <= 9) or (gx >= 19 and gx <= 20) or (gx >= 29 and gx <= 30) or (gx >= 40 and gx <= 41)) {
					// Cửa phòng họp
						is_floor <- true;
						is_wall <- false;
						base_color <- rgb(245, 245, 245);
						color <- base_color;
					} else {
						is_wall <- true;
						is_floor <- false;
						base_color <- rgb(80, 80, 80);
						color <- base_color;
					}

				}
				// --- C. Hành lang chính (gy 16..18) — nối thẳng ra 2 cửa thoát ---
				else if (gy >= 16 and gy <= 18) {
					is_floor <- true;
					is_wall <- false;
					base_color <- rgb(245, 245, 245);
					color <- base_color;
				}
				// --- D. Khu làm việc chung (gy 19..33) ---
				else if (gy >= 19 and gy <= 33) {
					if (((gy >= 21 and gy <= 24) or (gy >= 27 and gy <= 30)) and ((gx >= 7 and gx <= 12) or (gx >= 17 and gx <= 22) or (gx >= 27 and gx <= 32) or (gx >= 37 and gx <= 42))) {
					// Cụm bàn làm việc (vật cản)
						is_wall <- true;
						is_floor <- false;
						base_color <- rgb(120, 120, 120);
						color <- base_color;
					} else {
						is_room <- true;
						is_floor <- true;
						base_color <- #white;
						color <- base_color;
					}

				}
				// --- E. Hành lang chuyển tiếp (gy = 34) ---
				else if (gy = 34) {
					is_floor <- true;
					is_wall <- false;
					base_color <- rgb(245, 245, 245);
					color <- base_color;
				}
				// --- F. Vách ngăn Bếp – Kho (gy = 35) ---
				else if (gy = 35) {
					if ((gx >= 12 and gx <= 13) or (gx >= 34 and gx <= 35) or (gx >= 24 and gx <= 25)) {
						is_floor <- true;
						is_wall <- false;
						base_color <- rgb(245, 245, 245);
						color <- base_color;
					} else {
						is_wall <- true;
						is_floor <- false;
						base_color <- rgb(80, 80, 80);
						color <- base_color;
					}

				}
				// --- G. Khu vực phía dưới (gy 36..45) ---
				else if (gy >= 36 and gy <= 45) {
				// Bếp / Pantry — góc dưới trái (gx 4..22)
					if (gx >= 4 and gx <= 22) {
						if ((gx >= 5 and gx <= 6 and gy >= 38 and gy <= 43) or (gy >= 43 and gy <= 44 and gx >= 5 and gx <= 18)) {
						// Kệ bếp (vật cản)
							is_wall <- true;
							is_floor <- false;
							base_color <- rgb(160, 120, 90);
							color <- base_color;
						} else {
							is_room <- true;
							is_kitchen <- true;
							is_floor <- true;
							base_color <- rgb(255, 243, 224);
							color <- base_color;
						}

					}
					// Tường ngăn Bếp – Kho (gx = 23)
					else if (gx = 23) {
						is_wall <- true;
						is_floor <- false;
						base_color <- rgb(80, 80, 80);
						color <- base_color;
					}
					// Hành lang sảnh nối (gx 24..25)
					else if (gx >= 24 and gx <= 25) {
						is_floor <- true;
						is_wall <- false;
						base_color <- rgb(245, 245, 245);
						color <- base_color;
					}
					// Kho / Phòng nghỉ — góc dưới phải (gx 26..45)
					else if (gx >= 26 and gx <= 45) {
						if ((gy >= 38 and gy <= 42) and ((gx >= 29 and gx <= 31) or (gx >= 37 and gx <= 39))) {
						// Kệ kho (vật cản)
							is_wall <- true;
							is_floor <- false;
							base_color <- rgb(140, 140, 140);
							color <- base_color;
						} else {
							is_room <- true;
							is_floor <- true;
							base_color <- rgb(240, 245, 235);
							color <- base_color;
						}

					} 
				} 
			} 
		}

		exit_cells <- floor_cell where (each.is_exit);

		// Khi tác tử dùng: do goto target: xxx on: room_graph;
		// → GAMA tự tìm đường A* trên đồ thị này, 100% không bước lên ô tường.
		list<floor_cell> walkable <- floor_cell where (each.is_floor);
		room_graph <- as_distance_graph(walkable, 1.5);

		// Log kiểm tra
		write "========================================";
		write "KHOI TAO BAN DO: exit_cells = " + length(exit_cells) + " o, room_graph da san sang";
		write "========================================";
	}

	// --- Tạo Lửa và Lính cứu hộ ---
	action setup_fire_and_rescuers {
	// A. Tạo lửa tại Bếp
		list<floor_cell> kitchen_cells <- floor_cell where (each.is_kitchen and not each.is_wall);
		if (!empty(kitchen_cells)) {
			create Fire number: nb_initial_fires {
				location <- one_of(kitchen_cells).location;
				ask floor_cell(location) {
					is_fire <- true;
					is_fire_hazard <- true;
					color <- rgb(231, 76, 60);
				}

			}

		}

		// B. Tạo Firefighter & Rescuer bên ngoài tòa nhà
		list<floor_cell> outside_cells <- floor_cell where (each.is_outside and not each.is_wall);
		if (!empty(outside_cells)) {
			create Firefighter number: nb_firefighters {
				location <- one_of(outside_cells).location;
			}

			create Rescuer number: nb_rescuers {
				location <- one_of(outside_cells).location;
			}

		}

		write "========================================";
		write "KHOI TAO: " + length(Firefighter) + " Firefighter, " + length(Rescuer) + " Rescuer, " + length(Fire) + " Fire";
		write "========================================";
	}

	// ===== Cập nhật chỉ số toàn cục mỗi cycle =====
	reflex update_metrics {
		nb_panic <- Evacuee count (each.panic_level > 70.0);
	}

	reflex update_smoke when: (every(1 #cycle)) {
		// 1. Nguồn sinh khói từ các ổ lửa đang hoạt động
		ask Fire where (each.is_active) {
			floor_cell fc <- floor_cell(location);
			if (fc != nil) {
				fc.smoke_density <- 1.0;
				fc.is_fire_hazard <- true;
				ask fc {
					do update_color;
				}
			}
		}

		// 2. Khuếch tán khói lan truyền nhanh (chỉ lan khi còn lửa đang cháy để tránh khói tự bơm bất tử)
		if (!empty(Fire)) {
			loop times: 2 {
				list<floor_cell> smoky_cells <- floor_cell where (each.smoke_density > 0.05 and not each.is_outside);
				ask smoky_cells {
					float transfer <- self.smoke_density * smoke_spread_rate;
					list<floor_cell> safe_neighbors <- self.neighbors where (each.is_floor and not each.is_wall and not each.is_outside);
					ask safe_neighbors {
						if (self.smoke_density < myself.smoke_density) {
							self.smoke_density <- min(0.90, self.smoke_density + transfer * smoke_spread_rate);
							if (self.smoke_density > 0.25) {
								self.is_fire_hazard <- true;
							}
							do update_color;
						}
					}
				}
			}
		}

		// 3. Khói tiêu tán dần ở những ô không có lửa (tan nhanh hơn khi đám cháy đã dập tắt hoàn toàn)
		float dissipate_rate <- empty(Fire) ? 0.035 : 0.015;
		ask floor_cell where (each.smoke_density > 0.0 and not each.is_fire) {
			self.smoke_density <- max(0.0, self.smoke_density - dissipate_rate);
			self.is_fire_hazard <- (self.smoke_density > 0.25);
			do update_color;
		}
	}
}

// ============ GRID  ============
grid floor_cell width: grid_width height: grid_height {
	bool is_wall <- false;
	bool is_floor <- true;
	bool is_exit <- false;
	bool is_fire <- false;
	bool is_fire_hazard <- false;
	bool is_room <- false;
	bool is_kitchen <- false;
	bool is_outside <- false;
	float smoke_density <- 0.0;
	rgb base_color <- #white;
	rgb color <- #white;

	action update_color {
		if (is_fire) {
			color <- rgb(231, 76, 60);
		} else if (is_exit) {
			color <- rgb(46, 204, 113);
		} else if (smoke_density > 0.05) {
			int gray <- int(235 - smoke_density * 135);
			color <- rgb(gray, gray, gray);
		} else {
			color <- base_color;
		}
	}
}

		// ============ EVACUEE ============
species Evacuee skills: [moving] {
	float stamina <- 100.0;
	float panic_level <- 0.0;
	float speed <- rnd(0.5, 0.8);
	float vision <- 10.0;
	bool is_escaped <- false;
	string current_action <- "IDLE";

	float u_evacuate <- 0.0;
	float u_flee <- 0.0;
	float u_follow <- 0.0;
	float u_flock <- 0.0;

	action compute_utility {
		u_evacuate <- 0.0;
		u_flee     <- 0.0;
		u_follow   <- 0.0;
		u_flock    <- 0.0;

		floor_cell nearest_exit       <- empty(exit_cells) ? nil : (exit_cells closest_to self);
		Fire nearest_fire             <- empty(Fire) ? nil : (Fire closest_to self);
		
		// Người dân chỉ bám theo Nhân viên Cứu nạn (Rescuer) ĐÃ VÀO TRONG TÒA NHÀ (Tuyệt đối không bám Lính cứu hỏa vì họ đang tiến vào tâm lửa)
		list<Rescuer> inside_rescuers <- (Rescuer as list) where (floor_cell(each.location) != nil and not floor_cell(each.location).is_outside);
		Rescuer nearest_worker        <- empty(inside_rescuers) ? nil : (inside_rescuers closest_to self);
		
		floor_cell my_cell <- floor_cell(location);
		bool in_corridor   <- (my_cell != nil and my_cell.grid_y >= 16 and my_cell.grid_y <= 18);
		float dist_exit    <- (nearest_exit != nil) ? (self distance_to nearest_exit) : 999.0;
		float dist_fire    <- (nearest_fire != nil) ? (self distance_to nearest_fire) : 999.0;
		float dist_worker  <- (nearest_worker != nil) ? (self distance_to nearest_worker) : 999.0;

		// Điều kiện thấy lối thoát theo vision
		bool can_see_exit  <- (nearest_exit != nil) and (dist_exit < vision);
		bool worker_inside <- (nearest_worker != nil);

		// 1. FLEE_FIRE (Né lửa)
		if (nearest_fire != nil and dist_fire <= vision) {
			if (dist_fire <= 5.0) { u_flee <- u_flee + 50.0; }
			if (dist_fire <= 2.0) { u_flee <- u_flee + 50.0; }
			if (stamina < 40.0)   { u_flee <- u_flee + 30.0; }
		}

		// 2. EVACUATE 
		if (can_see_exit) {
			u_evacuate <- u_evacuate + 60.0;
			if (dist_exit <= 2.0) { u_evacuate <- u_evacuate + 40.0; }
			if (stamina < 20.0)   { u_evacuate <- u_evacuate + 40.0; }
		} else if (panic_level >= 25.0) {
			// Khi ngửi thấy khói / bất an (panic >= 25): Dù ở trong phòng hay đã ra hành lang,
			// tiếp tục nhận điểm EVACUATE để sơ tán thẳng tới cửa thoát hiểm 
			u_evacuate <- u_evacuate + 55.0;
		}

		// 3. FOLLOW_LEADER (Bám theo cứu hộ khi cứu hộ vào trong nhà)
		if (worker_inside and dist_worker <= 8.0) {
			u_follow <- u_follow + 50.0;
			if (!can_see_exit)      { u_follow <- u_follow + 30.0; }
			if (panic_level > 70.0) { u_follow <- u_follow + 30.0; }
		}

		// 4. FLOCK (Gộp nhóm )
		list<Evacuee> nearby_list <- Evacuee at_distance 5.0 where (each != self and not each.is_escaped);
		int nearby_evacuees_count <- length(nearby_list);

		if (!can_see_exit) {
			if (nearby_evacuees_count >= 3) { u_flock <- u_flock + 40.0; }
			// Chỉ cộng điểm hoảng loạn khi không bị lửa đe dọa trong 5 ô để FLEE_FIRE ưu tiên né lửa 
			if (nearby_evacuees_count >= 1 and panic_level > 50.0 and dist_fire > 5.0) {
				u_flock <- u_flock + 20.0;
			}
		}

		// BƯỚC SO SÁNH & TIE-BREAK (FLEE > EVACUATE > FOLLOW > FLOCK)
		float max_score <- max([u_flee, u_evacuate, u_follow, u_flock]);
		if (max_score <= 0.0) {
			current_action <- "IDLE"; // Đứng một mình, chưa thấy cửa, chưa có cứu hộ: Ở YÊN
		} else if (u_flee = max_score) {
			current_action <- "FLEE_FIRE";
		} else if (u_evacuate = max_score) {
			current_action <- "EVACUATE";
		} else if (u_follow = max_score) {
			current_action <- "FOLLOW_LEADER";
		} else {
			current_action <- "FLOCK";
		}
	}	
	
	action flee_from (Fire target) {	
		if (target != nil) {
			// Tính điểm đối xứng ngược hướng với ngọn lửa
			point flee_point <- self.location + (self.location - target.location);
			if ((self.location distance_to target.location) = 0.0) {
				floor_cell current_cell <- floor_cell(location);
				if (current_cell != nil) {
					list<floor_cell> escape_cells <- current_cell.neighbors where (each.is_floor and not each.is_wall and not each.is_fire and (each.location distance_to target.location) > 0.0);
					if (!empty(escape_cells)) {
						flee_point <- one_of(escape_cells).location;
					}
				}
			}
			
			do goto target: flee_point on: room_graph;
	}
}
	action evacuate (floor_cell target_exit) {
		floor_cell my_cell <- floor_cell(location);
		bool in_corridor   <- (my_cell != nil and my_cell.grid_y >= 16 and my_cell.grid_y <= 18);

		// Nếu còn ở trong phòng kín và chưa thấy cửa thoát hiểm: Di chuyển ra ô hành lang gần nhất
		if (!in_corridor and (target_exit = nil or (self distance_to target_exit) >= vision)) {
			list<floor_cell> corridor_cells <- floor_cell where (each.is_floor and not each.is_wall and each.grid_y >= 16 and each.grid_y <= 18);
			floor_cell exit_to_corridor     <- empty(corridor_cells) ? nil : (corridor_cells closest_to self);
			if (exit_to_corridor != nil) {
				do goto target: exit_to_corridor.location on: room_graph;
			}
		} else if (target_exit != nil) {
			// Cơ chế nghẽn dòng người khi chen chúc tại cửa hẹp / cửa thoát hiểm
			int crowd_count <- length(Evacuee at_distance 1.5 where (each != self and not each.is_escaped));
			float speed_factor <- max(0.4, 1.0 - (crowd_count * 0.15)); // Giảm tốc độ rõ rệt khi chen lấn
			
			do goto target: target_exit speed: speed * speed_factor on: room_graph;
		}
	}

	action follow_leader (RescueWorker leader) {
		if (leader != nil) {
	        float dist_to_leader <- self distance_to leader;
	        
	        // Khi cách xa Cứu hộ (> 2.0 ô): bám theo vị trí của Cứu hộ
	        if (dist_to_leader > 2.0) {
	            do goto target: leader.location on: room_graph;
	        } 
	        // Khi đã đến sát Cứu hộ (<= 2.0 ô): cùng di chuyển theo hướng về lối thoát hiểm gần nhất
	        else {
	            floor_cell target_exit <- empty(exit_cells) ? nil : (exit_cells closest_to self);
	            if (target_exit != nil) {
	                do goto target: target_exit.location on: room_graph;
	            }
	        }
    	}
	}

	action flock {
		// Bán kính nhận diện bạn bè 
		list<Evacuee> nearby_evacuees <- Evacuee at_distance 5.0 where (each != self and not each.is_escaped);
		
		if (!empty(nearby_evacuees)) {
			// 1. Tính trọng tâm cụm người (bao gồm cả bản thân)
			list<Evacuee> group_members <- nearby_evacuees + self;
			point center <- mean(group_members collect each.location);
			
			floor_cell my_cell <- floor_cell(location);
			bool in_corridor   <- (my_cell != nil and my_cell.grid_y >= 16 and my_cell.grid_y <= 18);
			
			// 2. ĐỒNG BỘ CỬA THOÁT HIỂM MỤC TIÊU CHUNG CHO CẢ NHÓM:
			// Chọn cửa thoát hiểm gần nhất với TRỌNG TÂM CỤM (center), không chọn theo từng cá nhân để tránh tách nhóm tại giữa hành lang
			floor_cell group_exit <- empty(exit_cells) ? nil : (exit_cells closest_to center);
			
			point target_point <- nil;

			// Nếu ở trong phòng: Đi ra ô hành lang gần nhất với trọng tâm cụm
			if (!in_corridor) {
				list<floor_cell> corridor_cells <- floor_cell where (each.is_floor and not each.is_wall and each.grid_y >= 16 and each.grid_y <= 18);
				floor_cell exit_to_corridor     <- empty(corridor_cells) ? nil : (corridor_cells closest_to center);
				target_point <- (exit_to_corridor != nil) ? exit_to_corridor.location : self.location;
			} 
			// Nếu đã ở hành lang: Cả nhóm cùng đồng lòng đi tới cửa thoát hiểm chung group_exit
			else {
				target_point <- (group_exit != nil) ? group_exit.location : self.location;
			}

			// ĐỒNG BỘ TỐC ĐỘ: Đi cùng vận tốc để giữ vững cụm bầy đàn
			float group_speed <- min(nearby_evacuees collect each.speed);
			float sync_speed  <- min([speed, group_speed]);

			// Cơ chế nghẽn dòng người (Bottleneck)
			int crowd_count <- length(Evacuee at_distance 1.2 where (each != self and not each.is_escaped));
			float speed_factor <- max(0.5, 1.0 - (crowd_count * 0.15));
			
			do goto target: target_point speed: sync_speed * speed_factor on: room_graph;
		}
	}

	reflex main_decision {
		// 1. Cân bằng suy giảm thể lực và độ nhạy hoảng loạn theo thời gian thực
	    if (!empty(Fire)) {
	        stamina <- max(0.0, stamina - 0.1);
	        
	        // Cơ chế tăng panic cơ bản
	        float panic_inc <- panic_rate;
	        Fire nearest_fire <- empty(Fire) ? nil : (Fire closest_to self);
	        // Tăng độ nhạy hoảng loạn: khi lửa ở cự ly nguy hiểm (<= 3 ô), panic tăng nhanh hơn
	        if (nearest_fire != nil and (self distance_to nearest_fire) <= 3.0) {
	            panic_inc <- panic_inc + 1.0;
	        }
	        // Nhận biết khói: nếu ô đang đứng có khói lan tới -> ngửi thấy khói làm tăng độ bất an
	        floor_cell my_fc <- floor_cell(location);
	        if (my_fc != nil and my_fc.smoke_density > 0.05) {
	            panic_inc <- panic_inc + 0.5;
	            // Ngạt khói độc: đứng trong khói đặc (> 0.25) bị trừ stamina theo nồng độ khói
	            if (my_fc.smoke_density > 0.25) {
	                stamina <- max(0.0, stamina - (my_fc.smoke_density * smoke_damage_rate));
	            }
	        }
	        panic_level <- min(100.0, max(0.0, panic_level + panic_inc));
	    } else {
	        // Khi lửa đã dập tắt hoàn toàn -> môi trường an toàn, hoảng loạn hạ nhiệt dần
	        panic_level <- max(0.0, panic_level - 1.0);
	    }
	    
	    // Kiểm tra tử vong do kiệt sức
	    if (stamina <= 0.0 and not is_escaped) {
	        nb_dead <- nb_dead + 1;
	        write "[TỬ VONG] " + name + " đã tử vong vì kiệt sức tại cycle " + cycle;
	        do die;
	    }
	    // Tính điểm Utility
	    do compute_utility;
	    
	    // 2. Thực thi hành vi di chuyển dựa trên kết quả ma trận tiện ích
	    if (current_action = "FLEE_FIRE") {
	        Fire nearest_fire <- empty(Fire) ? nil : (Fire closest_to self);
	        if (nearest_fire != nil) {
	            do flee_from(nearest_fire);
	        }
	    } else if (current_action = "EVACUATE") {
	        floor_cell nearest_exit <- empty(exit_cells) ? nil : (exit_cells closest_to self);
	        if (nearest_exit != nil) {
	            do evacuate(nearest_exit);
	        }
	    } else if (current_action = "FOLLOW_LEADER") {
	        // Chỉ bám theo Nhân viên Cứu nạn (Rescuer) đã vào bên trong tòa nhà
	        list<Rescuer> inside_rescuers <- (Rescuer as list) where (floor_cell(each.location) != nil and not floor_cell(each.location).is_outside);
	        Rescuer leader <- empty(inside_rescuers) ? nil : (inside_rescuers closest_to self);
	        if (leader != nil) {
	            do follow_leader(leader);
	        }
	    } else if (current_action = "FLOCK") {
	        do flock;
	    }

	    // Lực đẩy va chạm (Separation): tránh các tác tử đè chồng lên nhau, tạo hiệu ứng chen lấn thật ở cửa
	    if (current_action != "IDLE") {
	        do apply_separation;
	    }
	    
	    // Kiểm tra an toàn khi vừa chạm ô cửa thoát hiểm (Exit)
	    floor_cell my_cell <- floor_cell(location);
	    if (my_cell != nil and my_cell.is_exit) {
	        is_escaped <- true;
	        nb_escaped <- nb_escaped + 1;
	        write "[THOÁT HIỂM] " + name + " đã thoát an toàn tại cycle " + cycle;
	        do die;
	    }
	}

	action apply_separation {
		// 1 ô lưới = 2.0x2.0; đường kính thân = 1.90 -> đẩy mạnh 2 lượt khi tâm < 2.10 để viền không đè nhau
		float min_dist <- 2.10;
		loop times: 2 {
			list<Evacuee> too_close <- Evacuee at_distance min_dist where (each != self and not each.is_escaped);
			if (!empty(too_close)) {
				point push <- {0.0, 0.0};
				ask too_close {
					point diff <- myself.location - self.location;
					float d <- sqrt(diff.x * diff.x + diff.y * diff.y);
					if (d > 0.01) {
						float strength <- (min_dist - d) / d;
						push <- {push.x + diff.x * strength, push.y + diff.y * strength};
					} else {
						push <- {push.x + rnd(-0.8, 0.8), push.y + rnd(-0.8, 0.8)};
					}
				}
				float p_len <- sqrt(push.x * push.x + push.y * push.y);
				if (p_len > 0.01) {
					float step_push <- min(0.9, p_len * 0.6);
					point next_loc <- {location.x + (push.x / p_len) * step_push, location.y + (push.y / p_len) * step_push};
					floor_cell next_cell <- floor_cell(next_loc);
					if (next_cell != nil and next_cell.is_floor and not next_cell.is_wall and not next_cell.is_fire) {
						location <- next_loc;
					}
				}
			}
		}
	}

	aspect default {
		rgb my_color <- #blue;
		if (current_action = "FLEE_FIRE") {
			my_color <- #red;
		} else if (current_action = "EVACUATE") {
			my_color <- #green;
		} else if (current_action = "FOLLOW_LEADER") {
			my_color <- #yellow;
		} else if (current_action = "FLOCK") {
			my_color <- rgb(155, 89, 182);
		}

		//Vòng hào quang thể hiện mức độ hoảng loạn (panic_level)
		rgb panic_color <- rgb(52, 152, 219, 100); // Xanh dịu (< 40)
		if (panic_level > 70.0) {
			panic_color <- rgb(231, 76, 60, 180); // Đỏ báo động (> 70)
		} else if (panic_level > 40.0) {
			panic_color <- rgb(243, 156, 18, 140); // Cam căng thẳng (40..70)
		}
		draw circle(1.30) color: panic_color;
		draw circle(0.95) color: my_color border: #black;

		point dir_target <- location + {cos(heading) * 1.35, sin(heading) * 1.35};
		draw line([location, dir_target]) color: #black end_arrow: 0.35;

		if (current_action != "IDLE") {
			draw current_action size: 0.9 color: #black at: location + {0, -0.9};
		}
	}
}

		// ============ RESCUEWORKER ============
species RescueWorker skills: [moving] {
	float stamina <- 200.0;
	float speed <- 1.2;
	float vision <- 15.0;
	rgb color <- #blue;
	bool is_recovering <- false; // Trạng thái đang rút lui ra sân để hồi sức / tiếp nước

	reflex stamina_loss {
		stamina <- max(0.0, stamina - 0.05);
	}

	reflex check_death {
		if (stamina <= 0.0) {
			nb_dead <- nb_dead + 1;
			write "[HY SINH] " + name + " đã hy sinh khi đang làm nhiệm vụ tại cycle " + cycle;
			do die;
		}

	}

	aspect default {
		draw circle(1.0) color: color border: #black;
	}

}

// ============ FIREFIGHTER ============
species Firefighter parent: RescueWorker {
	float water_supply    <- 100.0;
	string current_action <- "WANDER";

	float u_extinguish <- 0.0;
	float u_move_fire  <- 0.0;
	float u_wander     <- 0.0;

	// Biến đếm cycle tiếp nước ngoài sân
	int refill_timer <- 0;

	init {
		color <- #yellow;
	}

	// Ghi đè stamina_loss: Tạm dừng trừ stamina khi đã ra ngoài sân (is_outside)
	reflex stamina_loss {
		floor_cell my_cell <- floor_cell(location);
		if (my_cell != nil and not my_cell.is_outside) {
			stamina <- max(0.0, stamina - 0.05);
		}
	}

	// Tính toán điểm tiện ích (Utility)
	action compute_utility {
		// Kiểm tra thời gian trễ phản ứng cứu hộ (Dispatch Delay)
		if (cycle < rescue_dispatch_delay) {
			current_action <- "WAITING";
			return;
		}

		u_extinguish <- 0.0;
		u_move_fire  <- 0.0;
		u_wander     <- 0.0;

		Fire nearest_fire <- empty(Fire) ? nil : (Fire closest_to self);
		floor_cell nearest_exit <- empty(exit_cells) ? nil : (exit_cells closest_to self);

		// Kích hoạt trạng thái hồi phục khi cạn nước hoặc thể lực nguy kịch (< 25.0)
		if (water_supply <= 0.0 or stamina < 25.0) {
			is_recovering <- true;
		}

		// 1. Khi đang hồi phục hoặc đã dập sạch toàn bộ lửa -> WANDER (rút lui nạp nước / sơ cứu ngoài sân)
		if (is_recovering or nearest_fire = nil) {
			u_wander <- 100.0;
		} else {
			float dist_fire <- self distance_to nearest_fire;

			// EXTINGUISH: Khi ở ngay cạnh lửa (<= 1.5 ô) và còn nước -> Ưu tiên dập ngay
			if (dist_fire <= 1.5) {
				u_extinguish <- u_extinguish + 70.0;
				
				if (nearest_fire.intensity > 50.0) {
					u_extinguish <- u_extinguish + 30.0;
				}
				
				if (nearest_exit != nil and (nearest_fire distance_to nearest_exit) <= 3.0) {
					u_extinguish <- u_extinguish + 40.0;
				}
			}
			// MOVE_TO_FIRE: Khi còn nước và chưa tới gần (dist > 1.5 ô) -> Di chuyển thẳng tới ngọn lửa
			else {
				u_move_fire <- u_move_fire + 50.0;
				
				if (nearest_fire.intensity > 50.0) {
					u_move_fire <- u_move_fire + 20.0;
				}
			}
		}

		// 3. Phân giải hòa điểm chuẩn Tie-break: EXTINGUISH > MOVE_TO_FIRE > WANDER
		float max_score <- max([u_extinguish, u_move_fire, u_wander]);

		if (max_score <= 0.0) {
			current_action <- "WANDER";
		} else if (u_extinguish = max_score and water_supply > 0.0 and not is_recovering) {
			current_action <- "EXTINGUISH";
		} else if (u_move_fire = max_score and water_supply > 0.0 and not is_recovering) {
			current_action <- "MOVE_TO_FIRE";
		} else {
			current_action <- "WANDER";
		}
	}

	action extinguish (Fire target) {
		if (target != nil and water_supply > 0) {
			target.intensity <- target.intensity - 20.0;
			water_supply     <- max(0.0, water_supply - 5.0);

			if (target.intensity <= 0) {
				ask floor_cell(target.location) {
					is_fire        <- false;
					is_fire_hazard <- (smoke_density > 0.25);
					do update_color;
				}

				ask target {
					do die;
				}
			}
		}
	}

	// Logic quyết định di chuyển & dập lửa
	reflex main_decision {

		do compute_utility;

		if (current_action = "WAITING") {
			// Đang chờ lệnh điều động ngoài sân
			return;
		}

		Fire target_fire <- empty(Fire) ? nil : (Fire closest_to self);

		if (current_action = "EXTINGUISH") {
			if (target_fire != nil and (self distance_to target_fire <= 1.5)) {
				do extinguish(target_fire);
			}
		} else if (current_action = "MOVE_TO_FIRE") {
			if (target_fire != nil) {
				// Di chuyển trên room_graph tiếp cận ngọn lửa gần nhất
				do goto target: target_fire.location on: room_graph;
			}
		} else if (current_action = "WANDER") {
			floor_cell my_cell <- floor_cell(location);

			// A. TRƯỜNG HỢP CẦN RÚT LUI: HẾT NƯỚC (water_supply <= 0) HOẶC BỊ THƯƠNG / KIỆT SỨC (is_recovering)
			if (is_recovering or water_supply <= 0.0 or stamina < 25.0) {
				// Khi đã ra tới ngoài sân (is_outside)
				if (my_cell != nil and my_cell.is_outside) {
					// 1. Hồi phục thể lực ngoài không khí trong lành (sơ cứu tại chỗ)
					if (stamina < 100.0) {
						stamina <- min(100.0, stamina + 2.0);
					}

					// 2. Nếu hết nước -> tiếp nước đủ 20 cycle từ xe bồn
					if (water_supply <= 0.0) {
						refill_timer <- refill_timer + 1;
						if (refill_timer >= 20) {
							water_supply <- 100.0;
							refill_timer <- 0;
						}
					}

					// 3. Khắc phục dao động ngưỡng: Chỉ kết thúc hồi phục khi stamina >= 80.0 và đã đầy nước
					if (stamina >= 80.0 and water_supply > 0.0) {
						is_recovering <- false;
					}
				} 
				// Khi chưa ra tới sân -> di chuyển ra ô ngoài sân NGAY CẠNH CỬA THOÁT HIỂM gần nhất
				else {
					floor_cell nearest_exit <- empty(exit_cells) ? nil : (exit_cells closest_to self);
					list<floor_cell> outside_cells <- floor_cell where (each.is_outside and not each.is_wall);
					floor_cell safe_outside <- nil;
					if (nearest_exit != nil) {
						safe_outside <- outside_cells closest_to nearest_exit;
					} else {
						safe_outside <- empty(outside_cells) ? nil : (outside_cells closest_to self);
					}
					
					if (safe_outside != nil) {
						do goto target: safe_outside.location on: room_graph;
					}
				}
			} 
			// B. TRƯỜNG HỢP ĐÃ DẬP SẠCH LỬA (empty(Fire))
			else if (empty(Fire)) {
				// Khi đã dập sạch toàn bộ lửa -> rút lui ra ngoài sân an toàn cạnh cửa thoát hiểm
				if (my_cell = nil or not my_cell.is_outside) {
					floor_cell nearest_exit <- empty(exit_cells) ? nil : (exit_cells closest_to self);
					list<floor_cell> outside_cells <- floor_cell where (each.is_outside and not each.is_wall);
					floor_cell safe_outside <- (nearest_exit != nil) ? (outside_cells closest_to nearest_exit) : (outside_cells closest_to self);
					if (safe_outside != nil) {
						do goto target: safe_outside.location on: room_graph;
					}
				}
				// Nếu đã ra ngoài sân rồi -> dừng lại an toàn ở sân, không đi lang thang vào trong
			} 
			// C. TRƯỜNG HỢP CÒN NƯỚC VÀ CÒN LỬA (tuần tra tìm lửa)
			else {
				list<floor_cell> wander_cells <- floor_cell where (each.is_floor and not each.is_wall and not each.is_fire);
				if (!empty(wander_cells)) {
					do goto target: one_of(wander_cells).location on: room_graph;
				}
			}
		}
	}

	aspect default {
		draw rectangle(1.2, 1.2) color: color border: #black;
		point dir_target <- location + {cos(heading) * 1.3, sin(heading) * 1.3};
		draw line([location, dir_target]) color: #black end_arrow: 0.35;

		Fire nearby_fire <- empty(Fire) ? nil : (Fire closest_to self);
		if (nearby_fire != nil and (self distance_to nearby_fire) <= 1.5 and water_supply > 0) {
			draw line([location, nearby_fire.location]) color: #deepskyblue width: 2.0;
		}

		if (current_action != "IDLE") {
			draw current_action size: 0.9 color: #black at: location + {0, -1.0};
		}
	}
}

// ============ RESCUER ============
species Rescuer parent: RescueWorker {
	float calm_radius <- 4.0;
	string current_action <- "WANDER";
	float u_guide <- 0.0;
	float u_wander <- 0.0;

	init {
		color <- #cyan;
	}

	// Ghi đè stamina_loss: Tạm dừng trừ stamina khi đã ra ngoài sân (is_outside)
	reflex stamina_loss {
		floor_cell my_cell <- floor_cell(location);
		if (my_cell != nil and not my_cell.is_outside) {
			stamina <- max(0.0, stamina - 0.05);
		}
	}

	action compute_utility {
		// Kiểm tra thời gian trễ phản ứng cứu hộ (Dispatch Delay)
		if (cycle < rescue_dispatch_delay) {
			current_action <- "WAITING";
			return;
		}

		u_guide <- 0.0;
		u_wander <- 0.0;

		// Kích hoạt trạng thái hồi phục khi thể lực nguy kịch (< 25.0)
		if (stamina < 25.0) {
			is_recovering <- true;
		}

		// 1. Nếu đang trong trạng thái hồi phục -> ưu tiên rút lui ra ngoài sân để bảo toàn mạng sống
		if (is_recovering) {
			u_wander <- 100.0;
		} else {
			list<Evacuee> target_evacuees <- Evacuee where (not each.is_escaped);
			if (!empty(target_evacuees)) {
				// Điểm cơ bản khi có người cần hỗ trợ trong tòa nhà
				u_guide <- u_guide + 60.0;

				Evacuee nearest_evacuee <- target_evacuees closest_to self;
				if (nearest_evacuee != nil) {
					// Cộng điểm ưu tiên trạng thái khi người dân hoảng loạn cao
					if (nearest_evacuee.panic_level > 50.0) {
						u_guide <- u_guide + 30.0;
					}
					if (nearest_evacuee.panic_level > 80.0) {
						u_guide <- u_guide + 40.0;
					}
				}
			} else {
				u_wander <- 30.0;
			}
		}

		// Phân giải hòa điểm Tie-break: GUIDE > WANDER
		if (u_guide >= u_wander and u_guide > 0.0 and not is_recovering) {
			current_action <- "GUIDE";
		} else {
			current_action <- "WANDER";
		}
	}

	action guide (Evacuee target) {
		if (target != nil) {
			// 1. Kiểm tra xem đã có Evacuee nào ở sát bên trong bán kính calm_radius chưa
			list<Evacuee> nearby_evacuees <- Evacuee at_distance calm_radius where (not each.is_escaped);

			if (!empty(nearby_evacuees)) {
				// Trấn an những người đang ở gần
				ask nearby_evacuees {
					self.panic_level <- max(0.0, self.panic_level - 10.0);
				}
				// Cứu hộ dẫn đường di chuyển về phía lối thoát hiểm gần nhất
				floor_cell safe_exit <- empty(exit_cells) ? nil : (exit_cells closest_to self);
				if (safe_exit != nil) {
					do goto target: safe_exit.location on: room_graph;
				}
			} else {
				// Nếu chưa có Evacuee ở sát bên -> tiếp tục đi sâu vào trong để tìm và tiếp cận Evacuee
				do goto target: target.location on: room_graph;
			}
		}
	}

	reflex main_decision {
		do compute_utility;

		if (current_action = "WAITING") {
			// Đang chờ lệnh điều động ngoài sân
			return;
		}

		if (current_action = "GUIDE") {
			list<Evacuee> unguided_evacuees <- Evacuee where (not each.is_escaped);
			if (!empty(unguided_evacuees)) {
				// Chọn người dân chưa thoát gần nhất để đi tìm
				Evacuee target <- unguided_evacuees closest_to self;
				do guide(target);
			}
		} else {
			// WANDER: Khi không còn ai cần cứu HOẶC đang kiệt sức (is_recovering) -> rút lui ra ngoài sân an toàn
			floor_cell my_cell <- floor_cell(location);
			if (my_cell != nil and my_cell.is_outside) {
				// Hồi phục thể lực ngoài không khí trong lành
				if (stamina < 100.0) {
					stamina <- min(100.0, stamina + 2.0);
				}
				
				if (stamina >= 80.0) {
					is_recovering <- false;
				}
			} else {
				floor_cell nearest_exit <- empty(exit_cells) ? nil : (exit_cells closest_to self);
				list<floor_cell> outside_cells <- floor_cell where (each.is_outside and not each.is_wall);
				floor_cell safe_outside <- (nearest_exit != nil) ? (outside_cells closest_to nearest_exit) : (outside_cells closest_to self);
				if (safe_outside != nil) {
					do goto target: safe_outside.location on: room_graph;
				}
			}
		}
	}

	aspect default {
		draw circle(calm_radius) color: rgb(52, 152, 219, 25) border: #cyan;
		draw triangle(1.3) color: color border: #black;
		point dir_target <- location + {cos(heading) * 1.3, sin(heading) * 1.3};
		draw line([location, dir_target]) color: #black end_arrow: 0.35;

		if (current_action != "IDLE") {
			draw current_action size: 0.9 color: #black at: location + {0, -1.0};
		}
	}

}

// ============ FIRE ============
species Fire {
	float intensity <- 100.0;
	bool is_active <- true;
	rgb color <- #red;

	// 1. Lan truyền lửa ngẫu nhiên theo tỉ lệ fire_spread_rate
	reflex spread {
		if (is_active and flip(fire_spread_rate)) {
			floor_cell current_cell <- floor_cell(location);
			if (current_cell != nil) {
			// Không lan vào tường, ô đã có lửa, và không lan ra ngoài sân
				list<floor_cell> neighbor_cells <- current_cell.neighbors where (not each.is_wall and not each.is_fire and not each.is_outside);
				if (!empty(neighbor_cells)) {
					floor_cell target_cell <- one_of(neighbor_cells);
					target_cell.is_fire <- true;
					target_cell.is_fire_hazard <- true;
					create Fire {
						location <- target_cell.location;
						intensity <- 50.0; // Lửa mới tạo có intensity = 50
						ask target_cell {
							do update_color;
						}

					}

				}

			}

		}

	}

	// 2. Gây sát thương cho tác tử ở gần
	reflex damage {
	// Trừ stamina của Evacuee (bán kính <= 1.5 ô)
		list<Evacuee> nearby_evacuees <- Evacuee at_distance 1.5;
		ask nearby_evacuees {
			stamina <- max(0.0, stamina - fire_damage_evacuee);
		}

		// Trừ stamina của cứu hộ (phải gộp Firefighter + Rescuer vì RescueWorker bị rỗng)
		list<RescueWorker> nearby_workers <- (Firefighter + Rescuer) at_distance 1.5;
		ask nearby_workers {
			stamina <- max(0.0, stamina - fire_damage_worker);
		}

	}

	aspect default {
		float pulse <- sin(cycle * 30 + int(self) * 15);
		float flame_size <- (0.65 + 0.15 * pulse) * (intensity / 100.0);
		draw circle(flame_size * 1.35) color: rgb(231, 76, 60, 90);   // Quầng sáng đỏ tỏa nhiệt
		draw circle(flame_size) color: rgb(230, 81, 0);               // Thân ngọn lửa cam rực rỡ
		draw circle(flame_size * 0.45) color: rgb(255, 235, 59);      // Lõi nhiệt vàng sáng
	}

}

// ============ EXPERIMENT ============
experiment FireEvacuation type: gui {
	// Select Box chọn nhanh kịch bản (tự động cập nhật toàn bộ thanh trượt bên dưới)
	parameter "Kịch bản mô phỏng:" var: scenario_mode among: [
		"1. Chuẩn (40 người)",
		"2. Cháy lớn & Khói độc",
		"3. Hoảng loạn cực độ",
		"4. Thờ ơ / Chủ quan",
		"5. Cứu hộ tới trễ (Delay 45)",
		"6. Tùy chỉnh (Thủ công)"
	] category: "Chọn nhanh Kịch bản" on_change: {
		ask simulation { do apply_scenario; }
	};

	// Cấu hình tham số mô phỏng (Hỗ trợ kiểm thử Stress-test 50-200 tác tử)
	parameter "Số người sơ tán (Evacuees):" var: nb_evacuees min: 20 max: 200 step: 10 category: "Cấu hình Tác tử";
	parameter "Độ trễ cứu hộ (Dispatch Delay):" var: rescue_dispatch_delay min: 0 max: 60 step: 5 category: "Cấu hình Tác tử";
	parameter "Số lính cứu hỏa (Firefighters):" var: nb_firefighters min: 1 max: 5 step: 1 category: "Cấu hình Tác tử";
	parameter "Số nhân viên cứu nạn (Rescuers):" var: nb_rescuers min: 1 max: 4 step: 1 category: "Cấu hình Tác tử";
	parameter "Số ổ lửa ban đầu (Fires):" var: nb_initial_fires min: 1 max: 5 step: 1 category: "Môi trường";
	parameter "Tốc độ lan lửa (Spread Rate):" var: fire_spread_rate min: 0.02 max: 0.12 step: 0.01 category: "Môi trường";
	parameter "Tốc độ lan khói (Smoke Spread):" var: smoke_spread_rate min: 0.1 max: 1.0 step: 0.05 category: "Môi trường";

	// Thanh kéo tinh chỉnh trực tiếp độ hoảng loạn & sát thương
	parameter "Tốc độ tăng hoảng loạn (Panic Rate):" var: panic_rate min: 0.1 max: 3.0 step: 0.1 category: "Cân bằng Sinh tồn";
	parameter "Hệ số sát thương ngạt khói (Smoke Damage):" var: smoke_damage_rate min: 0.0 max: 3.0 step: 0.2 category: "Cân bằng Sinh tồn";
	parameter "Sát thương lửa - Người dân:" var: fire_damage_evacuee min: 1.0 max: 15.0 step: 1.0 category: "Cân bằng Sinh tồn";
	parameter "Sát thương lửa - Cứu hộ:" var: fire_damage_worker min: 0.5 max: 10.0 step: 0.5 category: "Cân bằng Sinh tồn";

	output {
		display map {
			grid floor_cell;
			species Fire aspect: default;
			species Firefighter aspect: default;
			species Rescuer aspect: default;
			species Evacuee aspect: default;
		}

		display chart_view type: 2d refresh: every(1 #cycle) {
			chart "Thống kê sơ tán thời gian thực" type: series size: {1.0, 0.5} position: {0.0, 0.0} {
				data "Thoát thành công" value: nb_escaped color: #green;
				data "Tử vong" value: nb_dead color: #red;
				data "Đang hoảng loạn" value: (Evacuee count (each.panic_level > 70.0)) color: #orange;
			}

			chart "Số đám lửa còn lại" type: series size: {1.0, 0.5} position: {0.0, 0.5} {
				data "Đám lửa" value: length(Fire) color: #darkred;
			}

		}

	}

}

