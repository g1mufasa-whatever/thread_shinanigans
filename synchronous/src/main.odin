package main

import "core:c"
import "core:fmt"
import "core:prof/spall"
import "core:sync"
import "base:runtime"
import "core:math/rand"
import m "core:math"
import str "core:strings"
import rl "vendor:raylib"
import "vendor:raylib/rlgl"

// Convert physics coordinates to render coordinates
conv_coords :: proc(v: v2) -> v2 {
    return {v.x, -v.y}
}

spall_ctx: spall.Context
@(thread_local) spall_buffer: spall.Buffer

asset : rl.Texture2D

main :: proc() {

    /*
	spall_ctx = spall.context_create("trace_test.spall")
	defer spall.context_destroy(&spall_ctx)

	buffer_backing := make([]u8, spall.BUFFER_DEFAULT_SIZE)
	defer delete(buffer_backing)

	spall_buffer = spall.buffer_create(buffer_backing, u32(sync.current_thread_id()))
	defer spall.buffer_destroy(&spall_ctx, &spall_buffer)
    */

    rl.InitWindow(W_WIDTH, W_HEIGHT, "Fast Collision")
    defer rl.CloseWindow()

    asset = rl.LoadTexture("assets/big.png")
    defer rl.UnloadTexture(asset)

    particles = make([dynamic]Particle)
    defer delete(particles)

    rl.SetTargetFPS(target_fps)

    for !rl.WindowShouldClose() {
        input()
        if len(particles) < NUMBER_OF_PARTICLES && !pause {
            for i : f32 = 20.0; i > 0.0; i -= 1.0 { // in f32(0)..<20 {
                pos := v2 {2.0, f32(GRID_HEIGHT) - 10.0 - 1.1 * i}
                append(&particles, Particle { position = pos, last_position = pos, color = rl.RED})
                particles[len(particles)-1].last_position.x -= 0.2
            }
        }
        update()
        draw()
    }
}

// Automatic profiling of every procedure:

/*
@(instrumentation_enter)
spall_enter :: proc "contextless" (proc_address, call_site_return_address: rawptr, loc: runtime.Source_Code_Location) {
	spall._buffer_begin(&spall_ctx, &spall_buffer, "", "", loc)
}

@(instrumentation_exit)
spall_exit :: proc "contextless" (proc_address, call_site_return_address: rawptr, loc: runtime.Source_Code_Location) {
	spall._buffer_end(&spall_ctx, &spall_buffer)
}
*/

input :: proc() {
    if rl.IsMouseButtonDown(.RIGHT) do camera.offset += rl.GetMouseDelta()

    wheel := rl.GetMouseWheelMove()

    if wheel != 0.0 {
        camera.offset = rl.GetMousePosition()
        camera.target = mouse_world_pos

        scale_factor := f32(1.0 + (0.25 * abs(wheel)))
        if wheel < 0.0 do scale_factor = 1.0/scale_factor
        camera.zoom = rl.Clamp(camera.zoom * scale_factor, 0.125, 128.0)
    }

    if rl.IsKeyPressed(.SPACE) do pause = !pause
}



add_objects_to_grid :: proc() {
    collision_grid_clear()

    i := 0
    for p in particles {
        if p.position.x > 1.0 && p.position.x < f32(GRID_WIDTH - 1.0) &&
           p.position.y > 1.0 && p.position.y < f32(GRID_HEIGHT - 1.0) {
            collision_grid_add_particle(int(p.position.x), int(p.position.y), i)
        }
        i += 1
    }
}

update :: proc() {
    frame_time = rl.GetFrameTime()
    mouse_pos_x, mouse_pos_y = rl.GetMouseX(), rl.GetMouseY()
    mouse_world_pos = rl.GetScreenToWorld2D(v2{f32(mouse_pos_x), f32(mouse_pos_y)}, camera)

    time := frame_time == 0.0 ? target_frame_time : frame_time
    substep_frame_time : f32 = target_frame_time / f32(substep_count)
    dt := substep_frame_time

    if pause do return

    for _ in 0..<substep_count {
        add_objects_to_grid()

        collision_grid_solve_collision()

        {
            for i in 0 ..<len(particles) {
                particles[i].acceleration += gravity_force

                velocity := particles[i].position - particles[i].last_position

                VELOCITY_DAMPING: f32 : 40.0 // arbitrary, approximating air friction

                new_position := particles[i].position + velocity + (particles[i].acceleration - velocity * VELOCITY_DAMPING) * (dt * dt)

                particles[i].last_position = particles[i].position
                particles[i].position = new_position
                particles[i].acceleration = 0

                // world collision
                bound_position := v2{bound_rect.x, bound_rect.y}
                bound_size := v2{bound_rect.width, bound_rect.height}

                margin : f32 = PARTICLE_RADIUS * 4
                for dimension in 0 ..< 2 {
                    if particles[i].position[dimension] < bound_position[dimension] + margin {
                        particles[i].position[dimension] = bound_position[dimension] + margin
                        particles[i].did_colide = true
                    } else if particles[i].position[dimension] > bound_size[dimension] - margin {
                        particles[i].position[dimension] = bound_size[dimension] - margin
                        particles[i].did_colide = true
                    }
                }
            }
        }
    }
}

draw :: proc() {
    //spall.SCOPED_EVENT(&spall_ctx, &spall_buffer, #procedure)
    rl.ClearBackground(rl.BLACK)
    rl.BeginDrawing()

    rl.BeginMode2D(camera)

    line_thick : f32 = 0.1 * camera.zoom
    rect := bound_rect
    //rect.y = -rect.y
    rect.x -= line_thick
    rect.y = -rect.y-rect.height-line_thick
    rect.width += line_thick* 2
    rect.height += line_thick * 2

    rl.DrawRectangleLinesEx(rect, line_thick, rl.DARKGRAY)

    /*
    for x in 0..<GRID_WIDTH {
        for y in 0..<GRID_HEIGHT{
            rl.DrawRectangleV({f32(x), f32(-y-1)}, {0.9, 0.9}, {255, 0, 0, u8(collision_grid[x * GRID_HEIGHT + y].length +1) * 50})
        }
    }
    */

    /*
    for i in f32(0)..<20 {
        rl.DrawTextureEx(asset, conv_coords({2.0, f32(GRID_HEIGHT) - 10.0 - 1.1 * i})-v2(PARTICLE_RADIUS), 0, 1.0/538.0, rl.RED)
                //append(&particles, Particle { position = {2.0, 10.0 + 1.1 * i}})
    }
    */

    for i in 0..<len(particles) {
        rl.DrawTextureEx(asset, conv_coords(particles[i].position)-v2(PARTICLE_RADIUS), 0, 1.0/538.0, particles[i].did_colide ? rl.DARKPURPLE : rl.DARKBLUE )
        particles[i].did_colide = false
    }

    rl.EndShaderMode()
    rl.EndMode2D()

    rl.DrawFPS(10, 10)
    rl.DrawTextEx(
        rl.GetFontDefault(), rl.TextFormat("%f, %f", mouse_world_pos.x, mouse_world_pos.y), {10, 30}, 20, 1, rl.WHITE
    )
    rl.DrawTextEx(
        rl.GetFontDefault(), rl.TextFormat("%d, %d", current_max_query_size, max_query_size), {10, 50}, 20, 1, rl.WHITE
    )
    rl.DrawTextEx(
        rl.GetFontDefault(), rl.TextFormat("%f", camera.zoom), {10, 70}, 20, 1, rl.WHITE
    )
    rl.DrawTextEx(
        rl.GetFontDefault(), rl.TextFormat("%d", len(particles)), {10, 90}, 20, 1, rl.WHITE
    )



    rl.EndDrawing()
}
