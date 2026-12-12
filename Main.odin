package main

import "core:encoding/csv"
import "core:fmt"
import "core:os"
import "core:slice"
import "core:strings"
import "core:unicode/utf8"

SQ_SIZE : int : 3
BOARD_SIZE : int : SQ_SIZE * SQ_SIZE
board: [][]rune
board_pot: [][][dynamic]rune // potential values for board cells

Position :: struct {
    x: int,
    y: int,
}

read_sudoku_csv :: proc(csv_path : string) -> (result: [][]rune, ok:=true) {
	records : [][]rune
    data, err := os.read_entire_file(csv_path, context.allocator)
    if err != nil { return records, false}
    defer delete(data, context.allocator)

    // Parse CSV data
    r: csv.Reader
    r.trim_leading_space = true
    defer csv.reader_destroy(&r)
    csv.reader_init_with_string(&r, string(data))

    csv_records, _ := csv.read_all(&r)
    defer delete(csv_records)

	// Instantiate the boards
	length := len(csv_records)
	records = make([][]rune, length)
	board_pot = make([][][dynamic]rune, length)
	for x in 0..<length {
        // Allocate the secondary slice of length N for each element
        board_pot[x] = make([] [dynamic]rune, length)

		for y in 0..<length {
            // Initialize the innermost dynamic array
            board_pot[x][y] = make([dynamic]rune)
		}
	}
	fmt.println("len(board_pot): ", len(board_pot))
	

	for row, i in csv_records {
		rune_row := make([]rune, len(row))
		//fmt.println(row)
		for col, j in row {
			// Convert each string field to a []rune and assign it
			rune_row[j], _ = utf8.decode_rune_in_string(col)
		}
		records[i] = rune_row
	}
	
	return records, ok
}

read_sudoku_txt :: proc(txt_path : string) -> (result: [][][]rune, ok:=true) {
	records : [][][]rune

    // 1. Read the entire file into memory
    data, err := os.read_entire_file(txt_path, context.allocator)
	if err != nil {
        fmt.println("Error: Could not read file:", txt_path)
        return records, false
    }
    defer delete(data, context.allocator)

    // 2. Convert the byte slice raw data into an Odin string
    file_content := string(data)

    // 3. Set up a line iterator
    it := file_content

	// 4. Instantiate the boards

    line_number := 0
    for line in strings.split_lines_iterator(&it) {
		line_number += 1
	}
	records = make([][][]rune, line_number)
	board_pot = make([][][dynamic]rune, BOARD_SIZE)
	for x in 0..<BOARD_SIZE {
        // Allocate the secondary slice of BOARD_SIZE for each element
        board_pot[x] = make([] [dynamic]rune, BOARD_SIZE)

		for y in 0..<BOARD_SIZE {
            // Initialize the innermost dynamic array
            board_pot[x][y] = make([dynamic]rune)
		}
	}
	fmt.println("len(board_pot): ", len(board_pot))

	// re-read file and reset line numbers
    it = file_content
    line_number = 0
	// go through lines to poopulate boards
    for line in strings.split_lines_iterator(&it) {
        // Trim any trailing carriage returns (useful for Windows CRLF compatibility)
        trimmed_line := strings.trim_right_space(line)

        // Skip empty lines or comment lines
        if len(trimmed_line) == 0 || strings.has_prefix(trimmed_line, "#") {
            continue
        }

        // 4. Custom parsing logic
		records[line_number] = make([][]rune, BOARD_SIZE)
		for x in 0..<BOARD_SIZE {
			// Allocate the secondary slice of BOARD_SIZE for each element
			records[line_number][x] = make([]rune, BOARD_SIZE)

			for y in 0..<BOARD_SIZE {
				// Initialize the innermost dynamic array
				index := x * BOARD_SIZE + y
				records[line_number][x][y] = rune(trimmed_line[index])
			}
		}

        // Successfully parsed data
        //fmt.println(records[line_number])
        line_number += 1
    }
	
	return records, ok
}

update_board_pot :: proc(reset:=false) -> (ok:=true) {
	potential_runes : [dynamic]rune
	neighbors : [dynamic]rune
	for x in 0..<BOARD_SIZE {
		for y in 0..<BOARD_SIZE {
			pos := Position{x, y}
			potential_runes, ok = get_possible_values(pos)
			if board[x][y] == '.' {
				if reset {
					board_pot[x][y] = potential_runes
				} else {
					tmp_runes : [dynamic]rune
					for pot_rune in potential_runes {
						_, in_old_pot := slice.linear_search(board_pot[x][y][:], pot_rune)
						if in_old_pot{
							append(&tmp_runes, pot_rune)
						}
					}
					board_pot[x][y] = tmp_runes
				}
			} else {
				board_pot[x][y] = potential_runes
			}
		}
	}
	return ok
}

print_sudoku_board_pot :: proc(ignore_board:=false) {
	fmt.println("print_sudoku_board_pot")


	print_line_separator :: proc() {
		fmt.print("+ - - - + - - - + - - - +")
		fmt.print("+ - - - + - - - + - - - +")
		fmt.print("+ - - - + - - - + - - - +")
		fmt.println()
	}

	fmt.println()
	print_line_separator()
	print_line_separator()
	for a in 0..<SQ_SIZE {
		for b in 0..<SQ_SIZE {
			for w in 0..<SQ_SIZE {
				for x in 0..<SQ_SIZE {
					for y in 0..<SQ_SIZE {
						fmt.print('|')
						for z in 0..<SQ_SIZE {
							board_val := board[a*SQ_SIZE+b][x*SQ_SIZE+y]
							if board_val != '.' && !ignore_board
							{
								if z == 1 && w == 1 {
									fmt.print("", board_val)
								} else {
									fmt.print("", ' ')
								}
							} else {
								cell_val := rune(w*SQ_SIZE+z+1 + '0')
								_, found := slice.linear_search(board_pot[a*SQ_SIZE+b][x*SQ_SIZE+y][:], cell_val)
								if found
								{
									fmt.print("", cell_val)
								} else {
									fmt.print("", '.')
								}
							}
						}
						fmt.print(" ")
					}
					fmt.print("|")
				}
				fmt.println()
			}
			print_line_separator()
		}
		print_line_separator()
	}
	fmt.println()
}

print_sudoku_board :: proc() {
	fmt.println()
	total_filled := 0
	fmt.println("+ - - - + - - - + - - - +")
	for w in 0..<SQ_SIZE {
		for x in 0..<SQ_SIZE {
			for y in 0..<SQ_SIZE {
				fmt.print('|')
				for z in 0..<SQ_SIZE {
					temp_val := board[w*SQ_SIZE+x][y*SQ_SIZE+z]
					fmt.print("", temp_val)
					if temp_val != '.'
					{
						total_filled += 1
					}
				}
				fmt.print(" ")
			}
			fmt.println('|')
		}
		fmt.println("+ - - - + - - - + - - - +")
	}
	//fmt.println()
	fmt.println(total_filled, "/", BOARD_SIZE*BOARD_SIZE)
}

del_potential_vals :: proc(
	row: int,
	col: int,
	rune_slice: [dynamic]rune
) -> (num_del:int, ok:=true) {
	//fmt.println("rune_slice", rune_slice)
	new_rune_slice: [dynamic]rune
	for pot_rune in board_pot[row][col] {
		_, found := slice.linear_search(rune_slice[:], pot_rune)
		if !found {
			append(&new_rune_slice, pot_rune)
		}
	}
	num_del = len(board_pot[row][col]) - len(new_rune_slice)
	board_pot[row][col] = new_rune_slice
	if len(new_rune_slice) == 1 {
		board[row][col] = new_rune_slice[0]
		pop(&board_pot[row][col])
	}
	return num_del, ok
}

find_hidden_pairs :: proc(progress_ptr:^bool) -> (ok:=true) {
	box_ok := find_hidden_pairs_in_boxes(progress_ptr)
	row_ok := find_hidden_pairs_in_rows(progress_ptr)
	col_ok := find_hidden_pairs_in_cols(progress_ptr)
	ok = box_ok || col_ok || row_ok
	return ok
}

find_hidden_pairs_in_boxes :: proc(progress_made:^bool, dbg_log:=false) -> (ok:=true) {
	for i in 0..<SQ_SIZE {
		for j in 0..<SQ_SIZE {
			ok = find_hidden_pairs_in_box(progress_made, i, j, dbg_log)
		}
	}
	return ok
}

find_hidden_pairs_in_box :: proc(
	progress_made:^bool,
	x: int, y: int,
	dbg_log:=false
) -> (ok: bool) {
	pot_runes : [dynamic]rune
	rune_map : [SQ_SIZE][SQ_SIZE][dynamic]rune
	rune_counter : [BOARD_SIZE]int
	rune_pair : [2]rune
	rune_indices : [2]int
	if dbg_log{ fmt.println("box:", x, ",", y) }


	for i in 0..<BOARD_SIZE-1 {
		pos := Position{(SQ_SIZE * x) + i/3, (SQ_SIZE * y) + i%%3}
		pot := board_pot[pos.x][pos.y][:]
		if dbg_log{ fmt.println("pot:", pot) }
	}

	//*
	for i in 0..<BOARD_SIZE {
		pos1 := Position{(SQ_SIZE * x) + i/3, (SQ_SIZE * y) + i%%3}
		pot1 := board_pot[pos1.x][pos1.y][:]
		if dbg_log{ fmt.println("pos1:", pos1) }
		for j in i+1..<BOARD_SIZE {
			pos2 := Position{(SQ_SIZE * x) + j/3, (SQ_SIZE * y) + j%%3}
			if dbg_log{ fmt.println("pos2:", pos2) }
			are_equal := slice.equal(pot1, board_pot[pos2.x][pos2.y][:])
			if are_equal && len(pot1) == 2 {
				if dbg_log {
					fmt.println("pair found!")
					fmt.println(pos1, ": ", board_pot[pos1.x][pos1.y][:])
					fmt.println(pos2, ": ", board_pot[pos2.x][pos2.y][:])
				}
				num_del := 0
				for z in 0..<BOARD_SIZE {
					if dbg_log{ fmt.println("z:", z) }
					if i != z && j != z {
						pos := Position{(SQ_SIZE * x) + z/3, (SQ_SIZE * y) + z%%3}
						if dbg_log{ fmt.println(pos) }
						num_del, ok = del_potential_vals(pos.x, pos.y, board_pot[pos1.x][pos1.y])
					}
				}
				if num_del > 0 {
					//fmt.println("pair found in box! ", pos1, " , ", pos2, ": values", pot1)
					progress_made^ = true
				}
			}
		}
		if dbg_log{ fmt.println() }
	}
	// */
	found := false
	return true
}

find_hidden_pairs_in_rows :: proc(progress_made:^bool) -> (ok:=true) {
	rune_slice : [BOARD_SIZE][dynamic]rune
	rune_pair : [2]rune
	rune_indices : [2]int
	for x in 0..<BOARD_SIZE {
		for i in 0..<BOARD_SIZE {
			//fmt.println("i: ", i)
			if len(board_pot[x][i]) > 0 {
				for j in i+1..<BOARD_SIZE {
					//fmt.print(j, " ")
					if len(board_pot[x][j]) == 2 {
						are_equal := slice.equal(board_pot[x][i][:], board_pot[x][j][:])
						if are_equal {
							num_del := 0
							for z in 0..<BOARD_SIZE {
								if i != z && j != z {
									num_del, ok = del_potential_vals(x, z, board_pot[x][i])
								}
							}
							if num_del > 0 {
								//fmt.println("pair found in row [", x, "] cols [", i, ",", j, "]: values", board_pot[x][i])
								progress_made^ = true
							}
						}
					}
				}
			}
		}
	}
	return ok
}

find_hidden_pairs_in_cols :: proc(progress_made:^bool) -> (ok:=true) {
	rune_slice : [BOARD_SIZE][dynamic]rune
	rune_pair : [2]rune
	rune_indices : [2]int
	for y in 0..<BOARD_SIZE {
		for i in 0..<BOARD_SIZE {
			//fmt.println("i: ", i)
			if len(board_pot[i][y]) > 0 {
				for j in i+1..<BOARD_SIZE {
					//fmt.print(j, " ")
					if len(board_pot[j][y]) == 2 {
						are_equal := slice.equal(board_pot[i][y][:], board_pot[j][y][:])
						if are_equal {
							num_del := 0
							for z in 0..<BOARD_SIZE {
								if i != z && j != z {
									num_del, ok = del_potential_vals(z, y, board_pot[i][y])
								}
							}
							if num_del > 0 {
								//fmt.println("pair found in col [", y, "] rows [", i, ",", j, "]: values", board_pot[i][y])
								progress_made^ = true
							}
						}
					}
				}
			}
		}
	}
	return ok
}

is_subset :: proc(
	slice1: [dynamic]rune,
	slice2: [dynamic]rune
) -> (is_subset: bool, ok:=true) {
	if len(slice1) > len(slice2) {
		return false, ok
	}
	if slice.equal(slice1[:], slice2[:]) {
		return true, ok
	}
	for rune1 in slice1 {
		_, found := slice.linear_search(slice2[:], rune1)
		if !found {
			return false, ok
		}
	}
	return true, ok
}

find_hidden_sets :: proc(progress_ptr:^bool) -> (ok:=true) {
	box_ok := find_hidden_sets_in_boxes(progress_ptr)
	row_ok := find_hidden_sets_in_rows(progress_ptr)
	col_ok := find_hidden_sets_in_cols(progress_ptr)
	ok = box_ok || col_ok || row_ok
	return ok
}

find_hidden_sets_in_boxes :: proc(progress_made:^bool) -> (ok:=true) {
	for i in 0..<SQ_SIZE {
		for j in 0..<SQ_SIZE {
			ok = find_hidden_sets_in_box(progress_made, i, j)
		}
	}
	return ok
}

find_hidden_sets_in_box :: proc(
	progress_made:^bool,
	x: int,
	y: int,
	dbg_log:=false
) -> (ok:=true) {
	// Look for sets of size 3 or 4 (no need for 5 or 6 as they're compliments)
	for set_size in 3..<5 {
		if dbg_log { fmt.println("set_size: ", set_size) }
		// For each box, go through each cell
		for box_index1 in 0..<BOARD_SIZE {
			box_cell1 := Position{(SQ_SIZE * x) + box_index1/3, (SQ_SIZE * y) + box_index1%%3}
			// If the current cell has the set size we're looking for
			if len(board_pot[box_cell1.x][box_cell1.y]) == set_size {
				// Create dynamic slices to hold indices of interest
				box_cells : [dynamic]int
				append(&box_cells, box_index1)
				if dbg_log { fmt.println("set:", board_pot[box_cell1.x][box_cell1.y]) }
				// Go through this row again
				for box_index2 in 0..<BOARD_SIZE {
					box_cell2 := Position{(SQ_SIZE * x) + box_index2/3, (SQ_SIZE * y) + box_index2%%3}
					// If the row index is not the row of interest and there are potential values
					if box_index1 != box_index2 && len(board_pot[box_cell2.x][box_cell2.y]) > 0 {
						is_subset, ok := is_subset(board_pot[box_cell2.x][box_cell2.y], board_pot[box_cell1.x][box_cell1.y])
						// Add it to the box_cells slice
						if is_subset {
							append(&box_cells, box_index2)
							if dbg_log { fmt.println("subset:", board_pot[box_cell2.x][box_cell2.y]) }
						}
					}
				}
				//*
				if len(box_cells) >= set_size {
					if dbg_log { fmt.println("box_cells:", box_cells) }
					num_del := 0
					// Go through the row again
					for box_index3 in 0..<BOARD_SIZE {
						box_cell3 := Position{(SQ_SIZE * x) + box_index3/3, (SQ_SIZE * y) + box_index3%%3}
						_, found := slice.linear_search(box_cells[:], box_index3)
						// If this is not one of the indices of interest and there are multiple potential values
						tmp_copy := board_pot[box_cell1.x][box_cell1.y][:]
						if !found && len(tmp_copy) > 2 {
							// delete the any values from the set from this cell
							num_del, ok = del_potential_vals(box_cell3.x, box_cell3.y, board_pot[box_cell1.x][box_cell1.y])
							if num_del > 0 {
								//fmt.println("num_del:", num_del)
								//fmt.println("board_pot[row_x][col_y3]:", tmp_copy)
								progress_made^ = true
							}
						}
					}
				}
				//*/
			}
		}
	}
	return ok
}

find_hidden_sets_in_cols :: proc(progress_made:^bool, dbg_log:=false) -> (ok:=true) {
	// Look for sets of size 3 or 4 (no need for 5 or 6 as they're compliments)
	for set_size in 3..<5 {
		if dbg_log { fmt.println("set_size: ", set_size) }
		// Go through each column
		for col_y in 0..<BOARD_SIZE {
			// For each column, go through each row
			for row_x1 in 0..<BOARD_SIZE {
				// If the current cell has the set size we're looking for
				if len(board_pot[row_x1][col_y]) == set_size {
					// Create dynamic slices to hold indices of interest
					row_indices : [dynamic]int
					append(&row_indices, row_x1)
					if dbg_log { fmt.println("set:", board_pot[row_x1][col_y]) }
					// Go through this row again
					for row_x2 in 0..<BOARD_SIZE {
						// If the row index is not the row of interest and there are potential values
						if row_x1 != row_x2 && len(board_pot[row_x2][col_y]) > 0 {
							is_subset, ok := is_subset(board_pot[row_x2][col_y], board_pot[row_x1][col_y])
							// Add it to the row_indices slice
							if is_subset {
								append(&row_indices, row_x2)
								if dbg_log { fmt.println("subset:", board_pot[row_x2][col_y]) }
							}
						}
					}
					if len(row_indices) >= set_size {
						if dbg_log { fmt.println("row_indices:", row_indices) }
						num_del := 0
						// Go through the row again
						for row_x3 in 0..<BOARD_SIZE {
							_, found := slice.linear_search(row_indices[:], row_x3)
							// If this is not one of the indices of interest and there are multiple potential values
							if !found && len(board_pot[row_x1][col_y]) > 2 {
								// delete the any values from the set from this cell
								tmp_copy := board_pot[row_x1][col_y][:]
								num_del, ok = del_potential_vals(row_x3, col_y, board_pot[row_x1][col_y])
								if num_del > 0 {
									//fmt.println("num_del:", num_del)
									//fmt.println("board_pot[row_x1][col_y]:", tmp_copy)
									progress_made^ = true
								}
							}
						}
					}
				}
			}
		}
	}
	return ok
}

find_hidden_sets_in_rows :: proc(progress_made:^bool, dbg_log:=false) -> (ok:=true) {
	// Look for sets of size 3 or 4 (no need for 5 or 6 as they're compliments)
	for set_size in 3..<5 {
		if dbg_log { fmt.println("set_size: ", set_size) }
		// Go through each row
		for row_x in 0..<BOARD_SIZE {
			// For each row, go through each column
			for col_y1 in 0..<BOARD_SIZE {
				// If the current cell has the set size we're looking for
				if len(board_pot[row_x][col_y1]) == set_size {
					// Create dynamic slices to hold indices of interest
					col_indices : [dynamic]int
					append(&col_indices, col_y1)
					if dbg_log { fmt.println("set:", board_pot[row_x][col_y1]) }
					// Go through this row again
					for col_y2 in 0..<BOARD_SIZE {
						// If the col index is not the col of interest and there are potential values
						if col_y1 != col_y2 && len(board_pot[row_x][col_y2]) > 0 {
							is_subset, ok := is_subset(board_pot[row_x][col_y2], board_pot[row_x][col_y1])
							// Add it to the row_indices slice
							if is_subset {
								append(&col_indices, col_y2)
								if dbg_log { fmt.println("subset:", board_pot[row_x][col_y2]) }
							}
						}
					}
					if len(col_indices) >= set_size {
						if dbg_log { fmt.println("col_indices:", col_indices) }
						// Go through the column again
						for col_y3 in 0..<BOARD_SIZE {
							num_del := 0
							_, found := slice.linear_search(col_indices[:], col_y3)
							// If this is not one of the indices of interest and there are multiple potential values
							if !found && len(board_pot[row_x][col_y3]) > 2 {
								// delete any of the set's values from the cell
								tmp_copy := board_pot[row_x][col_y3][:]
								num_del, ok = del_potential_vals(row_x, col_y3, board_pot[row_x][col_y1])
								if num_del > 0 {
									//fmt.println("num_del:", num_del)
									//fmt.println("board_pot[row_x][col_y3]:", tmp_copy)
									progress_made^ = true
								}
							}
						}
					}
				}
			}
		}
	}
	return ok
}


find_hidden_strike_in_boxes :: proc(progress_ptr:^bool, dbg_log:=false) -> (ok:=true) {
	for box_row in 0..<SQ_SIZE {
		for box_col in 0..<SQ_SIZE {
			//if dbg_log { fmt.println("box: ", box_row, box_col) }
			ok = find_hidden_strike_in_box(progress_ptr, box_row, box_col, dbg_log)
		}
	}
	return ok
}


find_hidden_strike_in_box :: proc(
	progress_made:^bool,
	box_row: int,
	box_col: int,
	dbg_log:=false
) -> (ok:=true) {
	// For each box, go through each cell
	val_seen: [BOARD_SIZE]bool
	missing_runes : [dynamic]rune
	for box_index1 in 0..<BOARD_SIZE {
		cell_pos := Position{(SQ_SIZE * box_row) + box_index1/3, (SQ_SIZE * box_col) + box_index1%%3}
		// If the current cell has the set size we're looking for
		if board[cell_pos.x][cell_pos.y] != '.' {
			// if dbg_log { fmt.println("val_seen: ", val_seen) }
			val_seen[int(board[cell_pos.x][cell_pos.y]-'1')] = true
		}
	}
	for i in 0..<len(val_seen) {
		if !val_seen[i] {
			//if dbg_log { fmt.println("index: ", index) }
			append(&missing_runes, rune('0'+i+1))
		}
	}
	//if dbg_log { fmt.println("missing_runes from box", box_row, ",", box_col, ":", missing_runes) }
	for missing_rune in missing_runes {
		find_hidden_strike_in_cols(progress_made, missing_rune, box_row, box_col, dbg_log)
		find_hidden_strike_in_rows(progress_made, missing_rune, box_row, box_col, dbg_log)
	}
	return ok
}

			

find_hidden_strike_in_rows :: proc(
	progress_made:^bool,
	missing_rune: rune,
	box_row: int,
	box_col: int,
	dbg_log:=false
) -> (ok:=true) {
	/*
	Find cases where a potential value forms a strike line in a box_col
	+ - - - + - - - +    + - - - + - - - +
	| . . . | x x x |    | . . . | x x x |
	| . x x | x x x | => | . x x | . . . |
	| . . . | x x x |    | . . . | x x x |
	+ - - - + - - - +    + - - - + - - - +
	*/
	// Determine which rows the missing runes could be in for each box
	val_in_box_row: [SQ_SIZE]bool
	sub_row_index := 0
	count := 0
	for sub_row in 0..<SQ_SIZE {
		row_x1 := box_row*SQ_SIZE + sub_row
		//if dbg_log { fmt.println("col_y1: ", col_y1) }
		// For each column, go through each row
		for sub_col in 0..<SQ_SIZE {
			col_y1 := box_col*SQ_SIZE + sub_col

			_, in_pot := slice.linear_search(board_pot[row_x1][col_y1][:], missing_rune)
			// If the rune is in the potential values for the cell
			if in_pot{
				val_in_box_row[sub_row] = true
				sub_row_index = sub_row
				count+=1
				break
			}
		}
	}
	if count==1 {
		/*
		if dbg_log {
			fmt.print("box [", box_row, ",", box_col, "] -", sub_row_index, ": ")
			fmt.println("val_in_box_row for ", missing_rune, ": ", val_in_box_row)
		}
		*/
		//Strike rune from potential vals in column of interest
		num_del := 0
		row_x1 := box_row*SQ_SIZE + sub_row_index
		for box_col2 in 0..<SQ_SIZE {
			if box_col != box_col2 {
				for sub_col in 0..<SQ_SIZE {
					col_y1 := box_col2*SQ_SIZE + sub_col
					tmp_copy := board_pot[row_x1][col_y1][:]
					// delete the any values from the set from this cell
					my_runes: [dynamic]rune
					append(&my_runes, missing_rune)
					num_del, ok = del_potential_vals(row_x1, col_y1, my_runes)
					if num_del > 0 {
						//fmt.println("removed val", missing_rune, "from board_pot[", row_x1, "][", col_y1, "]:", tmp_copy)
						progress_made^ = true
					}
				}
			}
		}
	}
	return ok
}

find_hidden_strike_in_cols :: proc(
	progress_made:^bool,
	missing_rune: rune,
	box_row: int,
	box_col: int,
	dbg_log:=false
) -> (ok:=true) {
	/*
	Find cases where a potential value forms a strike line in a box_col
	+ - - - +      + - - - +
	| . . . |      | . . . |
	| . x . |      | . x . |
	| . X . |      | . x . |
	+ - - - +  =>  + - - - +
	| x x x |      | x . x |
	| x x x |      | x . x |
	| x x x |      | x . x |
	+ - - - +      + - - - +
	*/
	// Determine which columns the missing runes could be in for each box
	val_in_box_col: [SQ_SIZE]bool
	sub_col_index := 0
	count := 0
	for sub_col in 0..<SQ_SIZE {
		col_y1 := box_col*SQ_SIZE + sub_col
		//if dbg_log { fmt.println("col_y1: ", col_y1) }
		// For each column, go through each row
		for sub_row in 0..<SQ_SIZE {
			row_x1 := box_row*SQ_SIZE + sub_row

			_, in_pot := slice.linear_search(board_pot[row_x1][col_y1][:], missing_rune)
			// If the rune is in the potential values for the cell
			if in_pot{
				val_in_box_col[sub_col] = true
				sub_col_index = sub_col
				count+=1
				break
			}
		}
	}
	if count==1 {
		/*
		if dbg_log {
			fmt.print("box [", box_row, ",", box_col, "] -", sub_col_index, ": ")
			fmt.println("val_in_box_col for ", missing_rune, ": ", val_in_box_col)
		}
		*/
		//Strike rune from potential vals in column of interest
		num_del := 0
		col_y1 := box_col*SQ_SIZE + sub_col_index
		for box_row2 in 0..<SQ_SIZE {
			if box_row != box_row2 {
				for sub_row in 0..<SQ_SIZE {
					row_x1 := box_row2*SQ_SIZE + sub_row
					tmp_copy := board_pot[row_x1][col_y1][:]
					// delete the any values from the set from this cell
					my_runes: [dynamic]rune
					append(&my_runes, missing_rune)
					num_del, ok = del_potential_vals(row_x1, col_y1, my_runes)
					if num_del > 0 {
						//fmt.println("removed val", missing_rune, "from board_pot[", row_x1, "][", col_y1, "]:", tmp_copy)
						progress_made^ = true
					}
				}
			}
		}
	}
	return ok
}

find_pot_pair_blocks :: proc(progress_ptr:^bool, dbg_log:=false) -> (ok:=true) {
	//box_ok := find_pot_pair_blocks_in_boxes(progress_ptr) // not valid?
	row_ok := find_pot_pair_blocks_in_rows(progress_ptr, dbg_log)
	col_ok := find_pot_pair_blocks_in_cols(progress_ptr, dbg_log)
	ok = col_ok || row_ok // || box_ok
	return ok
}


find_pot_pair_blocks_in_cols :: proc(progress_made:^bool, dbg_log:=false) -> (ok:=true) {
	/*
	Find cases where a value is missing from a whole box_col
	If the potential value only fits in the same two cols for two of the box_cols
	Then remove the potential value from the cols of the remaining box
	+ - - - +    + - - - +
	| x x x |    | . . x |
	+ - - - +    + - - - +
	| x x . | -> | x x . |
	+ - - - +    + - - - +
	| x x . |    | x x . |
	+ - - - +    + - - - +
	*/
	for box_col in 0..<SQ_SIZE {
		if dbg_log { fmt.println("box_col: ", box_col) }
		val_seen: [BOARD_SIZE]bool
		missing_runes : [dynamic]rune
		for sub_col in 0..<SQ_SIZE {
			col_y1 := box_col*SQ_SIZE + sub_col
			//if dbg_log { fmt.println("col_y1: ", col_y1) }
			// For each column, go through each row, report values that have been seen
			for row_x1 in 0..<BOARD_SIZE {
				if board[row_x1][col_y1] != '.' {
					// if dbg_log { fmt.println("val_seen: ", val_seen) }
					val_seen[int(board[row_x1][col_y1]-'1')] = true
				}
			}
		}
		for i in 0..<len(val_seen) {
			if !val_seen[i] {
				//if dbg_log { fmt.println("index: ", index) }
				append(&missing_runes, rune('0'+i+1))
			}
		}
		//if dbg_log { fmt.println("missing_runes from box_col" , box_col, ":", missing_runes) }
		for missing_rune in missing_runes {
			// Determine which columns the missing runes could be in for each box
			val_in_box_col: [SQ_SIZE][SQ_SIZE]bool
			for sub_col in 0..<SQ_SIZE {
				col_y1 := box_col*SQ_SIZE + sub_col
				//if dbg_log { fmt.println("col_y1: ", col_y1) }
				// For each column, go through each row
				for box_row in 0..<SQ_SIZE {
					for sub_row in 0..<SQ_SIZE {
						row_x1 := box_row*SQ_SIZE + sub_row

						_, in_pot := slice.linear_search(board_pot[row_x1][col_y1][:], missing_rune)
						if in_pot {
							val_in_box_col[box_row][sub_col] = true
						}
					}
				}
			}
			if dbg_log { fmt.println("val_in_box_col for ", missing_rune, ": ", val_in_box_col) }
			for x1 in 0..<SQ_SIZE-1  {
				count := 0
				for y1 in 0..<SQ_SIZE  {
					if val_in_box_col[x1][y1] {
						count+=1
					}
				}
				// Search for cases where the missing rune is possible in two of the columns
				if count == 2 {
					for x2 in x1+1..<SQ_SIZE {
						if val_in_box_col[x1] ==  val_in_box_col[x2]{
							if dbg_log { fmt.println("box_col", box_col, "has missing_rune", missing_rune,  "has val_in_box pair: ", val_in_box_col[x1]) }
							if dbg_log { fmt.println("box rows of pair found in boxes: ", x1, "and", x2) }
							for x3 in 0..<SQ_SIZE {
								if x3 != x1 && x3 != x2 {
									//odd man out
									num_del := 0
									// if dbg_log { fmt.println("box row", x3, "can have pot values removed") }
									for x4 in 0..<SQ_SIZE {
										row_x1 := x3*SQ_SIZE + x4
										for sub_col in 0..<len(val_in_box_col[x1]) {
											col_y1 := box_col*SQ_SIZE + sub_col
											if val_in_box_col[x1][sub_col] {
												tmp_copy := board_pot[row_x1][col_y1][:]
												// delete the any values from the set from this cell
												my_runes: [dynamic]rune
												append(&my_runes, missing_rune)
												num_del, ok = del_potential_vals(row_x1, col_y1, my_runes)
												if num_del > 0 {
													//fmt.println("removed val", missing_rune, "from board_pot[", row_x1, "][", col_y1, "]:", tmp_copy)
													progress_made^ = true
												}
											}
										}
									}
									
								}
							}
						}
					}
				}
			}
		}
		if dbg_log { fmt.println() }
	}
	return ok
}


find_pot_pair_blocks_in_rows :: proc(progress_made:^bool, dbg_log:=false) -> (ok:=true) {
	/*
	Find cases where a value is missing from a whole box_col
	If the potential value only fits in the same two cols for two of the box_cols
	Then remove the potential value from the cols of the remaining box
	+ - - - +    + - - - +
	| x x x |    | x x . |
	+ - - - +    + - - - +
	| x x x | -> | x x . |
	+ - - - +    + - - - +
	| . . x |    | . . x |
	+ - - - +    + - - - +
	*/
	for box_row in 0..<SQ_SIZE {
		if dbg_log { fmt.println("box_row: ", box_row) }
		val_seen: [BOARD_SIZE]bool
		missing_runes : [dynamic]rune
		for sub_row in 0..<SQ_SIZE {
			row_x1 := box_row*SQ_SIZE + sub_row
			//if dbg_log { fmt.println("row_x1: ", row_x1) }
			// For each row, go through each col, report values that have been seen
			for col_y1 in 0..<BOARD_SIZE {
				if board[row_x1][col_y1] != '.' {
					//if dbg_log { fmt.println("val_seen: ", val_seen) }
					val_seen[int(board[row_x1][col_y1]-'1')] = true
				}
			}
		}
		for i in 0..<len(val_seen) {
			if !val_seen[i] {
				//if dbg_log { fmt.println("index: ", index) }
				append(&missing_runes, rune('0'+i+1))
			}
		}
		if dbg_log { fmt.println("missing_runes from box_row" , box_row, ":", missing_runes) }
		for missing_rune in missing_runes {
			// Determine which columns the missing runes could be in for each box
			val_in_box_row: [SQ_SIZE][SQ_SIZE]bool
			for sub_row in 0..<SQ_SIZE {
				row_x1 := box_row*SQ_SIZE + sub_row
				//if dbg_log { fmt.println("row_x1: ", row_x1) }
				// For each row, go through each column
				for box_col in 0..<SQ_SIZE {
					for sub_col in 0..<SQ_SIZE {
						col_y1 := box_col*SQ_SIZE + sub_col

						_, in_pot := slice.linear_search(board_pot[row_x1][col_y1][:], missing_rune)
						if in_pot {
							val_in_box_row[box_col][sub_row] = true
						}
					}
				}
			}
			if dbg_log { fmt.println("val_in_box_row for ", missing_rune, ": ", val_in_box_row) }
			for y1 in 0..<SQ_SIZE-1  {
				count := 0
				for x1 in 0..<SQ_SIZE  {
					if val_in_box_row[y1][x1] {
						count+=1
					}
				}
				// Search for cases where the missing rune is possible in two of the rows
				if count == 2 {
					for y2 in y1+1..<SQ_SIZE {
						if val_in_box_row[y1] ==  val_in_box_row[y2]{
							if dbg_log { fmt.println("box_row", box_row, "has missing_rune", missing_rune,  "has val_in_box pair: ", val_in_box_row[y1]) }
							if dbg_log { fmt.println("box cols of pair found in boxes: ", y1, "and", y2) }
							for y3 in 0..<SQ_SIZE {
								if y3 != y1 && y3 != y2 {
									//odd man out
									num_del := 0
									if dbg_log { fmt.println("col row", y3, "can have pot values removed") }
									for y4 in 0..<SQ_SIZE {
										col_y1 := y3*SQ_SIZE + y4
										for sub_row in 0..<len(val_in_box_row[y1]) {
											row_x1 := box_row*SQ_SIZE + sub_row
											if val_in_box_row[y1][sub_row] {
												tmp_copy := board_pot[row_x1][col_y1][:]
												// delete the any values from the set from this cell
												my_runes: [dynamic]rune
												append(&my_runes, missing_rune)
												num_del, ok = del_potential_vals(row_x1, col_y1, my_runes)
												if num_del > 0 {
													if dbg_log { fmt.println("removed val", missing_rune, "from board_pot[", row_x1, "][", col_y1, "]:", tmp_copy) }
													progress_made^ = true
												}
											}
										}
									}
									
								}
							}
						}
					}
				}
			}
		}
		if dbg_log { fmt.println() }
	}
	return ok
}


// True when two distinct cells share a row, column, or box.
cells_see_each_other :: proc(a, b: Position) -> bool {
    if a.x == b.x && a.y == b.y {
        return false
    }

    return a.x == b.x ||
           a.y == b.y ||
           (a.x / SQ_SIZE == b.x / SQ_SIZE &&
            a.y / SQ_SIZE == b.y / SQ_SIZE)
}


is_candidate_pair :: proc(candidates: []rune, a, b: rune) -> bool {
    return len(candidates) == 2 &&
           ((candidates[0] == a && candidates[1] == b) ||
            (candidates[0] == b && candidates[1] == a))
}


find_y_wing :: proc(progress_made:^bool, dbg_log:=true) -> (ok:=true) {
	// go through all cells in the board

	potential_pivots : [dynamic]Position
	for x in 0..<BOARD_SIZE {
		for y in 0..<BOARD_SIZE {
			if board[x][y] == '.' && len(board_pot[x][y]) == 2 {
				//if dbg_log { fmt.println("potential_pivot: ", x, ",", y) }
				append(&potential_pivots, Position{x, y})
			}
		}
	}

	local_progress := false
	for pivot in potential_pivots {
		//set the current cell as the pivot
		pivot_pot := board_pot[pivot.x][pivot.y][:]
		// if local progress has been made, reassess if the pivot has two potential values
		if local_progress && len(pivot_pot) != 2 {
			continue
		}
		//fmt.println("pivot:", pivot, "pivot_pot", pivot_pot)
		a := pivot_pot[0]
		b := pivot_pot[1]

		// go through through the board to try and find possible wings for the pivot
		for w1x in 0..<BOARD_SIZE {
			for w1y in 0..<BOARD_SIZE {
				if board[w1x][w1y] != '.' {
					continue
				}
				wing1 := Position{x = w1x, y = w1y}

				// does wing1 have two potential values
				wing1_pot := board_pot[w1x][w1y][:]
				if len(wing1_pot) != 2 {
					continue
				}

				// does wing1 share a row, column, or box with pivot?
				if !cells_see_each_other(pivot, wing1) {
					continue
				}

				// Wing 1 must be {A, C}, with C distinct from A/B.
				c: rune
				if wing1_pot[0] == a {
					c = wing1_pot[1]
				} else if wing1_pot[1] == a {
					c = wing1_pot[0]
				} else {
					continue
				}

				if c == b {
					continue
				}

				for w2x in 0..<BOARD_SIZE {
					for w2y in 0..<BOARD_SIZE {
						if board[w2x][w2y] != '.' {
							continue
						}
						wing2 := Position{x = w2x, y = w2y}

						if wing2.x == wing1.x &&
							wing2.y == wing1.y {
							continue
						}

						if !cells_see_each_other(pivot, wing2) {
							continue
						}
						wing2_pot := board_pot[w2x][w2y][:]
						// Wing 2 must be {B, C}.
						if !is_candidate_pair(wing2_pot, b, c) {
							continue
						}
						/*
						// If wing1 can see wing2, this is doing the same thing as find_hidden_sets_in_x
						// probably not an optimal way of finding such things?
						wings_see := cells_see_each_other(wing1, wing2)
						if wings_see {
							if dbg_log {
								fmt.println("wing1 sees wing2, continue")
								fmt.println("pivot:", pivot, "pivot_pot", pivot_pot)
								fmt.println("wing1:", wing1, "wing1_pot", wing1_pot)
								fmt.println("wing2:", wing2, "wing2_pot", wing2_pot)
							}
						    //continue
						}
						// */

						runes_removed := false
						for ty in 0..<BOARD_SIZE {
							for tx in 0..<BOARD_SIZE {
								if board[tx][ty] != '.' {
									continue
								}
								target := Position{x = tx, y = ty}

								// ignore of the target cell is the pivot cell
								if target.x == pivot.x &&
									target.y == pivot.y {
									continue
								}

								// cells_see_each_other excludes each wing itself.
								if !cells_see_each_other(target, wing1) ||
									!cells_see_each_other(target, wing2) {
									continue
								}    

								// delete the any values from the set from this cell
								target_pot := board_pot[tx][ty][:]
								my_runes: [dynamic]rune
								append(&my_runes, c)
								num_del, del_ok := del_potential_vals(tx, ty, my_runes)
								if num_del > 0 {
									progress_made^ = true
									local_progress = true
									runes_removed = true
									fmt.println("target_pot[", tx, "][", ty, "]:", target_pot)
								}
							}
						}
						if dbg_log && runes_removed {
							fmt.println(c, "removed from cells above ^")
							fmt.println("pivot:", pivot, "pivot_pot", pivot_pot)
							fmt.println("wing1:", wing1, "wing1_pot", wing1_pot)
							fmt.println("wing2:", wing2, "wing2_pot", wing2_pot)
							//fmt.println("wings_see:", wings_see)
							fmt.println("Y-wing success!\n")
						}
					}
				}
			}
		}
    }
	return ok
}


find_w_wing :: proc(progress_made:^bool, dbg_log:=false) -> (ok:=true) {
	Unit_Candidates :: struct {
		count: int,
		cells: [2]Position,
	}
	// Index units by row, column, then box. A digit with exactly two
	// candidates in a unit has a strong link between those cells.
	units: [3 * BOARD_SIZE][BOARD_SIZE]Unit_Candidates
	wings: [BOARD_SIZE * BOARD_SIZE]Position
	wing_count := 0
	for row in 0..<BOARD_SIZE {
		for col in 0..<BOARD_SIZE {
			if board[row][col] != '.' {
				continue
			}
			cell := Position{row, col}
			candidates := board_pot[row][col]
			if len(candidates) == 2 {
				wings[wing_count] = cell
				wing_count += 1
			}
			box := (row / SQ_SIZE) * SQ_SIZE + col / SQ_SIZE
			unit_indices := [3]int{row, BOARD_SIZE + col, 2 * BOARD_SIZE + box}
			for unit_index in unit_indices {
				for digit in candidates {
					entry := &units[unit_index][int(digit - '1')]
					if entry.count < len(entry.cells) {
						entry.cells[entry.count] = cell
					}
					entry.count += 1
				}
			}
		}
	}

	for wing1, i in wings[:wing_count] {
		pair := board_pot[wing1.x][wing1.y]
		for wing2 in wings[i+1:wing_count] {
			if cells_see_each_other(wing1, wing2) ||
				!is_candidate_pair(board_pot[wing2.x][wing2.y][:], pair[0], pair[1]) {
				continue
			}

			eliminations: [dynamic]rune
			defer delete(eliminations)
			for digit, j in pair {
				for &unit in units {
					link := &unit[int(digit - '1')]
					if link.count != 2 {
						continue
					}
					a, b := link.cells[0], link.cells[1]
					if (cells_see_each_other(wing1, a) && cells_see_each_other(wing2, b)) ||
						(cells_see_each_other(wing1, b) && cells_see_each_other(wing2, a)) {
						// At least one wing must hold the other digit.
						append(&eliminations, pair[1-j])
						break
					}
				}
			}
			if len(eliminations) == 0 {
				continue
			}

			removed := false
			for row in 0..<BOARD_SIZE {
				for col in 0..<BOARD_SIZE {
					target := Position{row, col}
					if board[row][col] != '.' ||
						!cells_see_each_other(target, wing1) ||
						!cells_see_each_other(target, wing2) {
						continue
					}
					for digit in eliminations {
						_, found := slice.linear_search(board_pot[row][col][:], digit)
						if found {
							num_del, del_ok := del_potential_vals(row, col, eliminations)
							if !del_ok {
								return false
							}
							removed = removed || num_del > 0
							break
						}
					}
				}
			}
			if removed {
				progress_made^ = true
				if dbg_log {
					fmt.println("W-Wing:", wing1, wing2, "eliminated", eliminations)
				}
				// Let the solve loop refresh candidates before finding another wing.
				return ok
			}
		}
	}
	return ok
}



find_xyz_wing :: proc(progress_made:^bool, dbg_log:=false) -> (ok:=true) {
	/*
	https://www.sudokuwiki.org/XYZ_wing
	*/
	potential_pivots : [dynamic]Position
	for x in 0..<BOARD_SIZE {
		for y in 0..<BOARD_SIZE {
			if board[x][y] == '.' && len(board_pot[x][y]) == 3 {
				if dbg_log { fmt.println("potential_pivot: ", x, ",", y) }
				append(&potential_pivots, Position{x, y})
			}
		}
	}

	for potential_pivot in potential_pivots {
		// see if there are any subsets on the pivot runes in adjacent rows/cols/box
		find_adjacent_subsets(potential_pivot, progress_made)
	}

	if dbg_log { fmt.println() }
	return ok
}


get_mask :: proc(pivot_runes:[dynamic]rune, subset_runes:[dynamic]rune) -> (ordered_mask:[SQ_SIZE]bool, ok:=true) {
	for pivot_rune, index in pivot_runes {
		//fmt.println("index", index)
		//fmt.println("pivot_rune", pivot_rune)
		_, found := slice.linear_search(subset_runes[:], pivot_rune)
		if found {
			//fmt.println("found")
			ordered_mask[index] = true
		}
	}
	return ordered_mask, ok
}

find_adjacent_subsets :: proc(pivot:Position, progress_made:^bool, dbg_log:=false) -> (ok:=true) {
	pivot_runes := board_pot[pivot.x][pivot.y]
	//if dbg_log {
	//	fmt.println("pivot:", pivot)
	//	fmt.println("pivot_runes:", pivot_runes)
	//}
	//box_ok := find_subsets_in_box(pivot, dbg_log)
	col_subset_indices, row_ok := find_subsets_in_row(pivot)//, dbg_log)
	row_subset_indices, col_ok := find_subsets_in_col(pivot)//, dbg_log)
	//investigate_adjacent_subsets(pivot, dbg_log) // needed? expanding below instead
	// If there are cell subsets in the neigbooring row and column
	if len(col_subset_indices) > 0 && len(row_subset_indices) > 0 {
		//fmt.println("col_subset_indices", col_subset_indices)
		for col_subset_index in col_subset_indices {
			pivot_box_col := pivot.y / 3
			subset_box_col := col_subset_index / 3
			col_in_pivot_box := subset_box_col == pivot_box_col
			ordered_row_mask: [SQ_SIZE]bool
			//fmt.println("board_pot[pivot.x][col_subset_index]", board_pot[pivot.x][col_subset_index])
			col_subset_pot_runes := board_pot[pivot.x][col_subset_index]
			ordered_col_mask, _ := get_mask(pivot_runes, col_subset_pot_runes)
			//if dbg_log { fmt.println("ordered_col_mask[", col_subset_index ,"]:", ordered_col_mask) }
			for row_subset_index in row_subset_indices {
				pivot_box_row := pivot.x / 3
				subset_box_row := row_subset_index / 3
				row_in_pivot_box := subset_box_row == pivot_box_row
				if row_in_pivot_box && col_in_pivot_box
				{ continue }
				row_subset_pot_runes := board_pot[row_subset_index][pivot.y]
				if slice.equal(row_subset_pot_runes[:], col_subset_pot_runes[:])
				{ continue }
				ordered_row_mask, _ := get_mask(pivot_runes, row_subset_pot_runes)
				//if dbg_log { fmt.println("ordered_row_mask[", row_subset_index ,"]:", ordered_row_mask) }
				for i in 0..<SQ_SIZE {
					if ordered_row_mask[i] && ordered_col_mask[i] {
						if dbg_log {
							//fmt.println("board_pot pot_vals", board_pot)
							fmt.println("pivot:", pivot)
							fmt.println("pivot_runes:", pivot_runes)
							fmt.println("col_in_pivot_box", col_in_pivot_box)
							fmt.println("row_in_pivot_box", row_in_pivot_box)
							fmt.println("col_subset_pot_runes", col_subset_pot_runes)
							fmt.println("row_subset_pot_runes", row_subset_pot_runes)
							fmt.println("ordered_col_mask[", col_subset_index ,"]:", ordered_col_mask)
							fmt.println("ordered_row_mask[", row_subset_index ,"]:", ordered_row_mask)
							fmt.print("Remove rune", pivot_runes[i], "from ")
							fmt.print("row", pivot.y, "and ")
							fmt.println("col", pivot.x)
						}
						del_runes: [dynamic]rune
						append(&del_runes, pivot_runes[i])
						num_del := 0
						// Go through each row again
						if row_in_pivot_box {
							for i in 0..<SQ_SIZE {
								row_x := subset_box_col * SQ_SIZE + i
								// If this is not the pivot or subset's col
								if row_x != row_subset_index && row_x != pivot.x  {
									// delete the any values from the set from this cell
									tmp_copy := board_pot[row_x][pivot.y][:]
									num_del, ok = del_potential_vals(row_x, pivot.y, del_runes)
									if num_del > 0 {
										fmt.println("board_pot[row_x][pivot.y]:", tmp_copy)
										progress_made^ = true
									}
								}
							}
						}
						if col_in_pivot_box {
							// Go through each col again
							for i in 0..<SQ_SIZE {
								col_y := subset_box_col * SQ_SIZE + i
								// If this is not the pivot or subset's col
								if col_y != col_subset_index && col_y != pivot.y  {
									// delete the any values from the set from this cell
									tmp_copy := board_pot[pivot.x][col_y][:]
									num_del, ok = del_potential_vals(pivot.x, col_y, del_runes)
									if num_del > 0 {
										fmt.println("board_pot[pivot.x][col_y]:", tmp_copy)
										progress_made^ = true
									}
								}
							}
						}
					}
				}
			}
		}
	}
	//ok = box_ok || col_ok || row_ok
	//if dbg_log { fmt.println() }
	return ok
}

investigate_adjacent_subsets :: proc(pivot:Position, dbg_log:=false) -> (ok:=true) {
	//ok = box_ok || col_ok || row_ok
	if dbg_log { fmt.println() }
	return ok
}

find_subsets_in_box :: proc(
	box: Position,
	dbg_log:=false
) -> (ok:=true) {
	// Look for sets of size 3 or 4 (no need for 5 or 6 as they're compliments)
	return ok
}

find_subsets_in_col :: proc(pivot:Position, dbg_log:=false) -> (row_subset_indices:[dynamic]int, ok:=true) {
	//Find rows in col where the potential runes are a subet of the pivot
	for row_x in 0..<BOARD_SIZE {
		// If the current cell has the set size we're looking for
		if len(board_pot[row_x][pivot.y]) == 2 && row_x != pivot.x {
			is_subset, ok := is_subset(board_pot[row_x][pivot.y], board_pot[pivot.x][pivot.y])
			// Add it to the row_indices slice
			if is_subset {
				append(&row_subset_indices, row_x)
				if dbg_log { fmt.println("row subset:", board_pot[row_x][pivot.y]) }
			}
		}
	}
	return row_subset_indices, ok
}

find_subsets_in_row :: proc(pivot:Position, dbg_log:=false) -> (col_subset_indices:[dynamic]int, ok:=true) {
	//Find cols in row where the potential runes are a subet of the pivot
	pivot_runes := board_pot[pivot.x][pivot.y]
	// Go through each row in column
	for col_y in 0..<BOARD_SIZE {
		// If the current cell has the set size we're looking for
		if len(board_pot[pivot.x][col_y]) == 2 && col_y != pivot.y {
			is_subset, ok := is_subset(board_pot[pivot.x][col_y], pivot_runes)
			// Add it to the row_indices slice
			if is_subset {
				append(&col_subset_indices, col_y)
				if dbg_log { fmt.println("col subset:", board_pot[pivot.x][col_y]) }
			}
		}
	}
	return col_subset_indices, ok
}

check_for_loners :: proc(progress_ptr:^bool, dbg_log:=false) -> (ok:=true) {
	/*
	Find cases where a potential value forms a strike line in a box_col
	*/
	box_ok := check_for_loners_in_boxes(progress_ptr, dbg_log)
	//print_sudoku_board_pot()
	col_ok := check_for_loners_in_columns(progress_ptr, dbg_log)
	//print_sudoku_board_pot()
	row_ok := check_for_loners_in_rows(progress_ptr, dbg_log)
	//print_sudoku_board_pot()
	ok = box_ok || col_ok || row_ok
	return ok
}

check_for_loners_in_rows :: proc(progress_ptr:^bool, dbg_log:=false) ->
(ok:=true) {
	pot_runes : [dynamic]rune
	rune_slice : [BOARD_SIZE][dynamic]rune
	rune_counter : [BOARD_SIZE]int

	for i in 0..<BOARD_SIZE {
		if dbg_log { fmt.println("row:", i) }
		for j in 0..<BOARD_SIZE {
			rune_counter[j] = 0
		}
		for j in 0..<BOARD_SIZE {
			pot_runes = board_pot[i][j]
			for pot_rune in pot_runes {
				//if dbg_log { fmt.print(pot_rune) }
				index := int(pot_rune - '0')
				//if dbg_log { fmt.print(index, ' ') }
				rune_counter[index-1] += 1
			}
			rune_slice[j] = pot_runes
			
		}
		if dbg_log { 
			fmt.println("rune_counter:", rune_counter)
			fmt.println("rune_slice:", rune_slice)
		}

		found := false
		for x in 0..<BOARD_SIZE {
			if rune_counter[x] == 1 {
				curr_rune := rune(x+1 + '0')
				for j in 0..<BOARD_SIZE {
					_, found = slice.linear_search(rune_slice[j][:], curr_rune)
					if found {
						progress_ptr^ = true
						pos := Position{i, j}
						if dbg_log { fmt.println("check_for_loners_in_rows - value for [", pos.x, "][", pos.y, "] determined:", curr_rune) }
						board[pos.x][pos.y] = curr_rune
						break
					}
				}
				if found {
					found = false
					break
				}
			}
		}
	}

	return ok
}

check_for_loners_in_columns :: proc(progress_ptr:^bool, dbg_log:=false) ->
(ok:=true) {
	pot_runes : [dynamic]rune
	rune_slice : [BOARD_SIZE][dynamic]rune
	rune_counter : [BOARD_SIZE]int

	for i in 0..<BOARD_SIZE {
		if dbg_log { fmt.println("column:", i) }
		for j in 0..<BOARD_SIZE {
			rune_counter[j] = 0
		}
		for j in 0..<BOARD_SIZE {
			pot_runes = board_pot[j][i]
			for pot_rune in pot_runes {
				if dbg_log { fmt.print(pot_rune) }
				index := int(pot_rune - '1')
				if dbg_log { fmt.print(index, ' ') }
				rune_counter[index] += 1
			}
			rune_slice[j] = pot_runes
			
		}
		if dbg_log { 
			fmt.println("rune_counter:", rune_counter)
			fmt.println("rune_slice:", rune_slice)
		}

		found := false
		for x in 0..<BOARD_SIZE {
			if rune_counter[x] == 1 {
				curr_rune := rune(x + '1')
				for j in 0..<BOARD_SIZE {
					_, found = slice.linear_search(rune_slice[j][:], curr_rune)
					if found {
						progress_ptr^ = true
						pos := Position{j, i}
						if dbg_log { fmt.println("check_for_loners_in_columns - value for [", pos.x, "][", pos.y, "] determined:", curr_rune) }
						board[pos.x][pos.y] = curr_rune
						break
					}
				}
				if found {
					found = false
					break
				}
			}
		}
	}

	return ok
}

check_for_loners_in_boxes :: proc(progress_ptr:^bool, dbg_log:=false) ->
(ok:=true) {
	for i in 0..<SQ_SIZE {
		for j in 0..<SQ_SIZE {
			ok = check_for_loners_in_box(i, j, progress_ptr, dbg_log)
		}
	}
	return ok
}

check_for_loners_in_box :: proc(x: int, y: int, progress_ptr:^bool, dbg_log:=false) ->
(ok:=true) {
	pot_runes : [dynamic]rune
	rune_map : [SQ_SIZE][SQ_SIZE][dynamic]rune
	rune_counter : [BOARD_SIZE]int
	box := Position{x,  y}
	if dbg_log { fmt.println("box:", x, ",", y) }

	for i in 0..<SQ_SIZE {
		for j in 0..<SQ_SIZE {
			pos := Position{(SQ_SIZE * box.x) + i, (SQ_SIZE * box.y) + j}
			pot_runes = board_pot[pos.x][pos.y]
			for pot_rune in pot_runes {
				//fmt.print(pot_rune)
				index := int(pot_rune - '0')
				//fmt.print(index, ' ')
				rune_counter[index-1] += 1
			}
			rune_map[i][j] = pot_runes
		}
	}

	//fmt.println("rune_counter:", rune_counter)
	//fmt.println("rune_map:", rune_map)
	found := false
	for x in 0..<BOARD_SIZE {
		if rune_counter[x] == 1 {
			curr_rune := rune(x+1 + '0')
			for i in 0..<SQ_SIZE {
				for j in 0..<SQ_SIZE {
					_, found = slice.linear_search(rune_map[i][j][:], curr_rune)
					if found {
						progress_ptr^ = true
						pos := Position{(SQ_SIZE * box.x) + i, (SQ_SIZE * box.y) + j}
						if dbg_log { fmt.println("check_for_loners_in_box - value for [", pos.x, "][", pos.y, "] determined:", curr_rune) }
						board[pos.x][pos.y] = curr_rune
						break
					}
				}
				if found {
					found = false
					break
				}
			}
		}
	}
	return ok
}

get_neighbors_in_box :: proc(x: int, y: int) -> 
(result: [dynamic]rune, ok:=true) {
	neighbors : [dynamic]rune
	box := Position{x/3,  y/3}
    // defer delete(box) not needed, Local variables are allocated on the stack and are deleted upon exit
	//fmt.println("box:", x/3, ",", y/3)

	for i in 0..<SQ_SIZE {
		for j in 0..<SQ_SIZE {
			pos := Position{(SQ_SIZE * box.x) + i, (SQ_SIZE * box.y) + j}
			//fmt.println(board[pos.x][pos.y])
			skip_cell := pos.x == x && pos.y == y
			if !skip_cell && board[pos.x][pos.y] != '.' {
    			append(&neighbors, board[pos.x][pos.y])
			}
		}
	}
	//fmt.println("neighbors in square:", neighbors)
	return neighbors, ok
}

get_neighbors_in_row :: proc(x: int, y: int) -> (result: [dynamic]rune, ok:=true) {
	neighbors : [dynamic]rune

	for i in 0..<BOARD_SIZE {
		if (i != y) && (board[x][i] != '.') {
    		append(&neighbors, board[x][i])
			//fmt.println(board[x][i])
		}
	}
	//fmt.println("neighbors in row:", neighbors)
	return neighbors, ok
}

get_neighbors_in_col :: proc(x: int, y: int) -> (result: [dynamic]rune, ok:=true) {
	neighbors : [dynamic]rune

	for i in 0..<BOARD_SIZE {
		if (i != x) && (board[i][y] != '.') {
    		append(&neighbors, board[i][y])
			//fmt.println(board[i][y])
		}
	}
	//fmt.println("neighbors in column:", neighbors)
	return neighbors, ok
}

get_possible_values :: proc(
	pos: Position,
	dbg_print:=false
) -> (result: [dynamic]rune, ok:=true) {
	possible_vals : [dynamic]rune

	if board[pos.x][pos.y] != '.' {
		//fmt.println("WARNING: already assigned a value!")
		return possible_vals, true
	}

	get_possible_val :: proc(runes: [dynamic]rune) -> (result: [dynamic]rune) {
		for i in 0..<BOARD_SIZE {
			curr_rune := rune(i + '1')
			_, found := slice.linear_search(runes[:], curr_rune)
			if !found {
				append(&result, curr_rune)
				return result
			}
		}
		return result
	}

	row_neighbors, _ := get_neighbors_in_row(pos.x, pos.y)
	//fmt.println("neighbors in row:", row_neighbors)
	if len(row_neighbors) == BOARD_SIZE-1 {
		return get_possible_val(row_neighbors), true
	}

	col_neighbors, _ := get_neighbors_in_col(pos.x, pos.y)
	//fmt.println("neighbors in column:", col_neighbors)
	if len(col_neighbors) == BOARD_SIZE-1 {
		return get_possible_val(col_neighbors), true
	}

	box_neighbors, _ := get_neighbors_in_box(pos.x, pos.y)
	//fmt.println("neighbors in square:", box_neighbors)
	if len(box_neighbors) == BOARD_SIZE-1 {
		return get_possible_val(box_neighbors), true
	}

	for i in 0..<BOARD_SIZE {
		curr_rune := rune(i+1 + '0')
		_, in_row := slice.linear_search(row_neighbors[:], curr_rune)
		_, in_col := slice.linear_search(col_neighbors[:], curr_rune)
		_, in_box := slice.linear_search(box_neighbors[:], curr_rune)
		if !in_row && !in_col && !in_box {
    		append(&possible_vals, curr_rune)
			//fmt.println(curr_rune)
		}
	}
	if len(possible_vals) == 1 && dbg_print {
		fmt.println("position:", pos)
		fmt.println("possible values:", possible_vals)
	}
	return possible_vals, ok
}

clean_up_stragglers :: proc(progress_ptr:^bool, dbg_log:=false) -> (ok:=true) {
	update_board_pot()
	stragglers_found := false
	for x in 0..<BOARD_SIZE {
		for y in 0..<BOARD_SIZE {
			if board[x][y] == '.' {
				if len(board_pot[x][y]) == 1 {
					fmt.println("position: {", x, ",", y, "} =", board_pot[x][y][0])
					board[x][y] = board_pot[x][y][0]
					stragglers_found = true
					progress_ptr^ = true
				}
			}
		}
	}
	if stragglers_found {
		// do another sweep
		ok = clean_up_stragglers(progress_ptr)
	}
	return ok
}

is_solved :: proc() -> (solved: bool) {
	for i in 0..<BOARD_SIZE {
		row_seen: [BOARD_SIZE]bool
		col_seen: [BOARD_SIZE]bool

		for j in 0..<BOARD_SIZE {
			r := board[i][j]
			c := board[j][i]

			if r < '1' || r > '9' || row_seen[int(r-'1')] {
				fmt.println("row", i, "not solved!")
				fmt.println("row_seen:", row_seen)
				return false
			}
			//fmt.println("col", int(c-'0'), "!")
			if c < '1' || c > '9' || col_seen[int(c-'1')] {
				fmt.println("col", i, " not solved!")
				fmt.println("col_seen:", col_seen)
				return false
			}

			row_seen[int(r-'1')] = true
			col_seen[int(c-'1')] = true
		}
	}

	for box_y in 0..<SQ_SIZE {
		for box_x in 0..<SQ_SIZE {
			box_seen: [BOARD_SIZE]bool

			for y in 0..<SQ_SIZE {
				for x in 0..<SQ_SIZE {
					r := board[box_y*SQ_SIZE+y][box_x*SQ_SIZE+x]
					if r < '1' || r > '9' || box_seen[int(r-'1')] {
						fmt.println("box", box_y, ",", box_y, "not solved!")
						//fmt.println("box_seen:", box_seen)
						return false
					}
					box_seen[int(r-'1')] = true
				}
			}
		}
	}
	return true
}


solve_board :: proc(dbg_log:=true) -> (solved:=false) {
	ok : bool
	print_sudoku_board()
	//print_sudoku_board_pot()
	progress_made : bool

	ok = clean_up_stragglers(&progress_made)
	if !ok { fmt.print("error") }

	for {
		//TODO - create algorithmic complexity rating O(n) vs O(n^2) to determine when to execute
		//Go through all of our algorithms, trying to fill in cells
		//print_sudoku_board_pot()//true)
		ok = check_for_loners(&progress_made, dbg_log)
		if dbg_log { fmt.println("^ check_for_loners - progress_made:", progress_made) }
		ok = find_hidden_pairs(&progress_made)
		if dbg_log { fmt.println("^ find_hidden_pairs - progress_made:", progress_made) }
		ok = find_hidden_sets(&progress_made)
		if dbg_log { fmt.println("^ find_hidden_sets - progress_made:", progress_made) }
		ok = find_pot_pair_blocks(&progress_made, dbg_log)
		if dbg_log { fmt.println("^ find_pot_pair_blocks - progress_made:", progress_made) }
		ok = find_hidden_strike_in_boxes(&progress_made, dbg_log)
		if dbg_log { fmt.println("^ find_hidden_strike_in_boxes - progress_made:", progress_made) }
		ok = find_xyz_wing(&progress_made, dbg_log)
		if dbg_log { fmt.println("^ find_xyz_wing - progress_made:", progress_made) }
		ok = find_y_wing(&progress_made, dbg_log)
		if dbg_log { fmt.println("^ find_y_wing - progress_made:", progress_made) }
		update_board_pot()
		print_sudoku_board_pot()//true)
		ok = find_w_wing(&progress_made, dbg_log)
		if dbg_log { fmt.println("^ find_w_wing - progress_made:", progress_made) }
		print_sudoku_board()
		print_sudoku_board_pot()//true)
		
		//update_board_pot()
		clean_up_stragglers(&progress_made)
		if dbg_log { fmt.println("^ clean_up_stragglers - progress_made:", progress_made) }
		
		if dbg_log { fmt.println("progress_made:", progress_made) }
		if !(progress_made) {
			break
		}
		progress_made = false
	}
	
	//print_sudoku_board_pot()
	//find_xyz_wing(&progress_made)
	solved = is_solved()
	print_sudoku_board()
	if !solved { print_sudoku_board_pot() }
	fmt.println("Solved:", solved)
	return solved
}

solve_txt :: proc(txt_file:string) {
	boards: [][][]rune
	txt_board: [][]rune
	txt_boards, ok := read_sudoku_txt(txt_file)
    if !ok { return }
	num_boards := len(txt_boards)

	solved_board := make([]bool, num_boards)
	num_failed := 0
	for txt_board, index in txt_boards
	{
		fmt.print("\n\nPUZZLE", index, "out of", num_boards)
		board = txt_board
		//print_sudoku_board()
		update_board_pot(reset=true)
		solved_board[index] = solve_board()
		if !solved_board[index] {
			//return
			num_failed += 1
		}
		//break
	}
	//fmt.println(solved_board)
	fmt.println("Solved", (num_boards-num_failed), "out of", num_boards)
}

solve_csv :: proc(csv_file:string) {
	ok : bool
	board, ok = read_sudoku_csv(csv_file)
    if !ok { return }
	update_board_pot(reset=true)
	solve_board()
}

main :: proc() {
	fmt.println("Sudoku start!")

	//solve_csv("sudoku_3.csv")
	solve_txt("sudoku_many.txt")

	fmt.println()
	fmt.println("Sudoku end!")
}