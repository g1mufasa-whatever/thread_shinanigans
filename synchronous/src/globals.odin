package main

import "core:c"
import "core:prof/spall"
import m "core:math"
import rl "vendor:raylib"

v2 :: rl.Vector2

v2i :: struct {
    x, y: int
}

W_WIDTH, W_HEIGHT :: 1280, 800
PARTICLE_RADIUS :: 0.5
GRID_SPACING :: PARTICLE_RADIUS*2
GRID_MULTIPLIER :: 3
GRID_WIDTH, GRID_HEIGHT : int : 76 * GRID_MULTIPLIER, 76 * GRID_MULTIPLIER
NUMBER_OF_PARTICLES :: 6000 * GRID_MULTIPLIER
GRID_SIZE :: GRID_WIDTH * GRID_HEIGHT

CELL_CAPACITY :: 4
CELL_MAX_IDX :: CELL_CAPACITY - 1

PARTICLE_MASS :: PARTICLE_RADIUS * PARTICLE_RADIUS * m.PI

mouse_world_pos : v2
mouse_pos_x, mouse_pos_y : c.int

bound_size : v2 = {f32(GRID_WIDTH), f32(GRID_HEIGHT)}

bound_half_size := bound_size/2

bound_rect := rl.Rectangle {
    x = 0, y = 0,
    width  = bound_size.x,
    height = bound_size.y
}

zoom : f32 = 3.5
camera : rl.Camera2D = {
    offset = { W_WIDTH/2.0-bound_half_size.x*zoom, W_HEIGHT/2.0+bound_half_size.y*zoom },
    target = { 0, 0 },
    rotation = 0,
    zoom     = zoom,
}

gravity_force := v2{0, -20}

frame_time : f32

target_fps : c.int = 60

target_frame_time := 1.0/f32(target_fps)

substep_count := 8

pause := true

current_max_query_size := 0
max_query_size := 0

collision_grid : [GRID_WIDTH*GRID_HEIGHT]Cell

particles : [dynamic] Particle
