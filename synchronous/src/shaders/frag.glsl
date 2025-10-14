#version 330

out vec4 FragColor;

struct Particle {
    vec2 last_position;
    vec2 position;
    vec2 acceleration;
    int  did_colide,
}; uniform Particle circle_pos[8000];

void main() {
    FragColor = vec4(1.0, 0, 0, 1.0);
}
