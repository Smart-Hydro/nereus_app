#version 460 core
#include <flutter/runtime_effect.glsl>

// Fondo de fluido de Nereus: ruido deformado (domain warping) con cintas de agua,
// líneas de luz tipo cáustica y un remolino que sigue al mouse o al dedo.
// Costo fijo: 4 octavas x 3 capas, sin bucles dependientes de datos.

uniform vec2 uSize;
uniform float uTime;
uniform vec2 uMouse;      // 0..1, ya suavizado
uniform vec2 uVel;        // velocidad suavizada del puntero
uniform float uDark;      // 0 claro, 1 oscuro
uniform float uIntensity; // 0..1: fuerza visual del efecto

out vec4 fragColor;

float hash(vec2 p) {
  p = fract(p * vec2(123.34, 456.21));
  p += dot(p, p + 45.32);
  return fract(p.x * p.y);
}

float noise(vec2 p) {
  vec2 i = floor(p);
  vec2 f = fract(p);
  f = f * f * (3.0 - 2.0 * f);
  return mix(
    mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
    mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x),
    f.y
  );
}

float fbm(vec2 p) {
  float v = 0.0;
  float a = 0.5;
  mat2 m = mat2(1.6, 1.2, -1.2, 1.6);
  for (int i = 0; i < 4; i++) {
    v += a * noise(p);
    p = m * p;
    a *= 0.5;
  }
  return v;
}

void main() {
  vec2 frag = FlutterFragCoord().xy;
  vec2 uv = frag / uSize;
  float aspect = uSize.x / uSize.y;
  vec2 p = (uv - 0.5) * vec2(aspect, 1.0) * 1.7;
  vec2 m = (uMouse - 0.5) * vec2(aspect, 1.0) * 1.7;

  float t = uTime * 0.06;

  // El puntero revuelve el fluido: remolino + arrastre en su dirección.
  vec2 d = p - m;
  float r2 = dot(d, d);
  float pull = exp(-r2 * 1.4) * uIntensity;
  p += (vec2(-d.y, d.x) * 0.42 + uVel * 0.9) * pull;

  vec2 q = vec2(fbm(p + vec2(0.0, t)), fbm(p + vec2(5.2, 1.3) - t));
  vec2 rr = vec2(
    fbm(p + 3.0 * q + vec2(1.7, 9.2) + t * 1.3),
    fbm(p + 3.0 * q + vec2(8.3, 2.8) - t * 1.1)
  );
  float f = fbm(p + 3.0 * rr);

  // Cintas de agua (masa) y líneas de luz (isobandas finas).
  float body = smoothstep(0.22, 0.85, f);
  float lines = 1.0 - abs(2.0 * fract(f * 3.2 + t * 2.0) - 1.0);
  lines = pow(lines, 4.5);

  vec3 navy = vec3(0.098, 0.212, 0.396);
  vec3 blue = vec3(0.176, 0.373, 0.682);
  vec3 aqua = vec3(0.133, 0.612, 0.737);
  vec3 lime = vec3(0.839, 0.859, 0.071);

  vec3 baseLight = vec3(0.957, 0.965, 0.973);
  vec3 baseDark = vec3(0.027, 0.075, 0.094);
  vec3 base = mix(baseLight, baseDark, uDark);

  vec3 water = mix(aqua, blue, smoothstep(0.2, 0.9, q.x));
  water = mix(water, navy, smoothstep(0.55, 1.0, rr.y) * 0.6);

  float bodyAmt = mix(0.62, 0.70, uDark) * uIntensity;
  float lineAmt = mix(0.42, 0.55, uDark) * uIntensity;

  vec3 col = mix(base, water, body * bodyAmt);
  col = mix(col, lime, lines * lineAmt * (0.4 + 0.6 * body));

  // Brillo suave alrededor del puntero.
  float glow = exp(-r2 * 4.0) * uIntensity;
  col = mix(col, mix(aqua, lime, 0.45), glow * mix(0.30, 0.40, uDark));

  // Viñeta: el borde se calma para que el contenido respire.
  float vig = smoothstep(1.35, 0.35, length((uv - 0.5) * vec2(aspect, 1.0)));
  col = mix(base, col, 0.72 + 0.28 * vig);

  fragColor = vec4(col, 1.0);
}
