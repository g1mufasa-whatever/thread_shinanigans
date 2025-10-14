package main

import "core:fmt"
import "core:thread"
import "core:mem"
import "base:runtime"
import m "core:math"
import "core:math/linalg"
import "core:prof/spall"
import rl "vendor:raylib"

Cell :: struct {
	particle_ids: [CELL_CAPACITY]int,
	length:     int,
}

cell_add_particle :: proc(cell: ^Cell, particle_id: int) {
    cell.particle_ids[cell.length] = particle_id
    cell.length += int(cell.length < CELL_MAX_IDX)
}

cell_clear :: proc(cell: ^Cell) {
    cell.length = 0
}

cell_remove :: proc(cell: ^Cell, id: int) {
    for i := 0; i < cell.length; i += 1 {
        if cell.particle_ids == id {
            cell.particle_ids[i] = cell.particle_ids[cell.length - 1]
            cell.length -= 1
            return
        }
    }
}

collision_grid_add_particle :: proc(x, y, particle: int) {
    id := x * GRID_HEIGHT + y
    // Add to grid
    cell_add_particle(&collision_grid[id], particle)
}

collision_grid_clear :: proc() {
    for &c in &collision_grid {
        c.length = 0
    }
}

collision_grid_solve_collision_threaded :: proc(task: thread.Task) {
    //spall.SCOPED_EVENT(&spall_ctx, &spall_buffer, #procedure)

    data := cast(^TaskInfo)task.data

    for idx := data.start; idx < data.end; idx += 1 {
        cell := collision_grid[idx]
        for i in 0..<cell.length {
            p_idx := cell.particle_ids[i]

            check_cells_collisions(p_idx, collision_grid[idx - 1]);
            check_cells_collisions(p_idx, collision_grid[idx]);
            check_cells_collisions(p_idx, collision_grid[idx + 1]);
            check_cells_collisions(p_idx, collision_grid[idx + GRID_HEIGHT - 1]);
            check_cells_collisions(p_idx, collision_grid[idx + GRID_HEIGHT    ]);
            check_cells_collisions(p_idx, collision_grid[idx + GRID_HEIGHT + 1]);
            check_cells_collisions(p_idx, collision_grid[idx - GRID_HEIGHT - 1]);
            check_cells_collisions(p_idx, collision_grid[idx - GRID_HEIGHT    ]);
            check_cells_collisions(p_idx, collision_grid[idx - GRID_HEIGHT + 1]);
        }
    }

}

collision_grid_solve_collisions :: proc() {
    //spall.SCOPED_EVENT(&spall_ctx, &spall_buffer, #procedure)

    SLICE_COUNT  : int : THREAD_COUNT * 2;
    SLICE_SIZE   : int : (GRID_WIDTH / SLICE_COUNT) * GRID_HEIGHT
    LAST_CELL    : int : (2 * (THREAD_COUNT - 1) + 2) * SLICE_SIZE

    // Find collisions in two passes to avoid data races

    task_allocator : mem.Allocator
    task_allocator = runtime.nil_allocator()

    thread.pool_start(&thread_pool)

    // First collision pass
    for i in 0..<THREAD_COUNT {
        task_info := &task_array[i]

        start := 2 * i * SLICE_SIZE
        end   := start + SLICE_SIZE

        task_info^ = { start = start, end = end }

        thread.pool_add_task(
            &thread_pool, task_allocator,
            collision_grid_solve_collision_threaded,
            task_info, i
        )
    }

    // Eventually process rest if the grid is not divisible by thread count
    if (LAST_CELL < GRID_SIZE) {
        task_info := &task_array[THREAD_COUNT]
        task_info^ = { start = LAST_CELL, end = GRID_SIZE }

        thread.pool_add_task(
            &thread_pool, task_allocator,
            collision_grid_solve_collision_threaded,
            task_info, THREAD_COUNT
        )
    }

    thread.pool_finish(&thread_pool) // join

    thread.pool_start(&thread_pool)

    // Second collision pass
    for i in 0..<THREAD_COUNT {
        task_info := &task_array[i]

        start := (2 * i + 1) * SLICE_SIZE
        end   := start + SLICE_SIZE

        task_info^ = { start = start, end = end }

        thread.pool_add_task(
            &thread_pool, task_allocator,
            collision_grid_solve_collision_threaded,
            task_info, i
        )
    }

    thread.pool_finish(&thread_pool) // join
}

check_cells_collisions :: proc(p_idx: int, c: Cell) {
    for i := 0; i < c.length; i += 1 {
        solve_collision(p_idx, c.particle_ids[i])
    }
}

solve_collision :: proc(i, j: int) {
    response_coef: f32 = 1.0
    eps: f32 = 0.0001
    o2_o1: v2 = particles[i].position - particles[j].position
    dist2: f32 = o2_o1.x * o2_o1.x + o2_o1.y * o2_o1.y
    if (dist2 < 1.0 && dist2 > eps) {
        dist: f32 = m.sqrt(dist2)
        // Radius are all equal to 1.0f
        delta: f32 = response_coef * 0.5 * (1.0 - dist)
        col_vec: v2 = (o2_o1 / dist) * delta
        particles[i].position += col_vec
        particles[j].position -= col_vec
        particles[i].did_colide = true
        particles[j].did_colide = true
    }
}

Particle :: struct {
    color : rl.Color,
    // Verlet
    last_position : v2,
    position : v2,
    acceleration : v2,
    did_colide : bool,
}

