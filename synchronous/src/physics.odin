package main

import "core:fmt"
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

collision_grid_solve_collision :: proc() {
    spall.SCOPED_EVENT(&spall_ctx, &spall_buffer, #procedure)

    for idx := 0; idx < GRID_SIZE; idx += 1 {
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

    /*
    // Skip left and right columns
    for x := 1; x < GRID_WIDTH - 1; x += 1 {
        // Skip top and bottom rows
        for y := 1; y < GRID_HEIGHT- 1; y += 1 {
            current_cell := collision_grid[x * GRID_HEIGHT + y]// [y * GRID_WIDTH + x]
            for dx := -1; dx <= 1; dx += 1 {
                for dy := -1; dy <= 1; dy += 1 {
                    other_cell := collision_grid[x * GRID_HEIGHT + y] //[(y+dy) * GRID_WIDTH + (x+dx)]
                    check_cells_collisions(current_cell, other_cell)
                }
            }
        }
    }
    */
}

check_cells_collisions :: proc(p_idx: int, c: Cell) {
    for i := 0; i < c.length; i += 1 {
        solve_collision(p_idx, c.particle_ids[i])
    }

    /*
    for cidx_1 in 0..<current_cell.length {
        for cidx_2 in 0..<other_cell.length {
            obj_idx_1 := current_cell.particle_ids[cidx_1]
            obj_idx_2 := other_cell.particle_ids[cidx_2]
            if obj_idx_1 != obj_idx_2 {
                solve_collision(obj_idx_1, obj_idx_2)
            }
        }
    }
    */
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

particle_update :: proc(p: ^Particle, dt: f32) {
    velocity := p.position - p.last_position

    VELOCITY_DAMPING :: 40.0 // arbitrary, approximating air friction

    new_position := p.position + velocity + (p.acceleration - velocity * VELOCITY_DAMPING) * (dt * dt)

    p.last_position = p.position
    p.position = p.last_position
    p.acceleration = 0
}

particle_get_speed :: proc(p: Particle) -> f32 {
    s := p.position - p.last_position
    return m.sqrt(s.x * s.x + s.y * s.y)
}
