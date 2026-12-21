#version 460 core
#include <flutter/runtime_effect.glsl>

// Fondo de agua de Nereus: luz cáustica (como el fondo de una piscina) vista a
// través de una superficie con oleaje suave. El puntero deja una estela
// continua que se abre y se apaga, como un dedo arrastrado por el agua.
// Costo fijo: sin bucles dependientes de datos.

uniform vec2 uSize;
uniform float uTime;      // segundos (ya escalados por la velocidad)
uniform float uDark;      // 0 claro, 1 oscuro
uniform float uIntensity; // 0..1: fuerza visual del efecto
// Estela del puntero: 12 muestras (xy = posición 0..1, z = edad en segundos,
// w = fuerza; 0 = libre). La onda nace a lo largo de los segmentos entre
// muestras consecutivas, así que el trazo es continuo.
uniform vec4 uT0;
uniform vec4 uT1;
uniform vec4 uT2;
uniform vec4 uT3;
uniform vec4 uT4;
uniform vec4 uT5;
uniform vec4 uT6;
uniform vec4 uT7;
uniform vec4 uT8;
uniform vec4 uT9;
uniform vec4 uT10;
uniform vec4 uT11;

out vec4 fragColor;

float aspect;

vec2 hash2(vec2 p) {
  p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
  return fract(sin(p) * 43758.5453);
}

float noise(vec2 p) {
  vec2 i = floor(p);
  vec2 f = fract(p);
  f = f * f * (3.0 - 2.0 * f);
  float a = hash2(i).x;
  float b = hash2(i + vec2(1.0, 0.0)).x;
  float c = hash2(i + vec2(0.0, 1.0)).x;
  float d = hash2(i + vec2(1.0, 1.0)).x;
  return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

// Bordes de celdas de Voronoi animadas: la red de luz de las cáusticas.
float cells(vec2 p, float t) {
  vec2 i = floor(p);
  vec2 f = fract(p);
  float f1 = 8.0;
  float f2 = 8.0;
  for (int y = -1; y <= 1; y++) {
    for (int x = -1; x <= 1; x++) {
      vec2 g = vec2(float(x), float(y));
      vec2 o = hash2(i + g);
      o = 0.5 + 0.42 * sin(t + 6.2831 * o);
      float d = length(g + o - f);
      if (d < f1) {
        f2 = f1;
        f1 = d;
      } else if (d < f2) {
        f2 = d;
      }
    }
  }
  return f2 - f1;
}

float caustic(vec2 p, float t) {
  vec2 warp = vec2(noise(p * 0.9 + t * 0.05), noise(p * 0.9 - t * 0.04 + 5.3));
  vec2 a = p * 2.6 + (warp - 0.5) * 1.6;
  float e1 = cells(a, t * 0.55);
  float e2 = cells(a * 1.6 + 3.7, t * 0.45 + 2.0);
  float l1 = 1.0 - smoothstep(0.0, 0.13, e1);
  float l2 = 1.0 - smoothstep(0.0, 0.09, e2);
  return l1 * 0.7 + l2 * 0.3;
}

vec2 toP(vec2 uv01) {
  return (uv01 - 0.5) * vec2(aspect, 1.0) * 1.7;
}

// Un segmento de la estela: devuelve la onda (x), su gradiente (yz) y la
// fuerza de la envolvente (w), que sirve de peso para mezclar segmentos.
// `wob` deforma el frente con ruido para que no sea un anillo perfecto.
vec4 wakeSeg(vec2 p, vec4 a, vec4 b, float wob) {
  // Si una punta tiene fuerza 0, la onda se desvanece hacia ella (sin cortes).
  if (a.w <= 0.0 && b.w <= 0.0) return vec4(0.0);
  vec2 A = toP(a.xy);
  vec2 B = toP(b.xy);
  vec2 ab = B - A;
  float h = clamp(dot(p - A, ab) / max(dot(ab, ab), 1e-6), 0.0, 1.0);
  vec2 dv = p - (A + ab * h);
  float d = max(length(dv), 1e-4);
  float age = mix(a.z, b.z, h);
  float s = mix(a.w, b.w, h);
  // El frente se abre rápido y se va frenando: como cada punto del trazo nace
  // en otro momento, la estela forma una V que se abre hacia atrás.
  float front = 0.03 + 0.42 * (1.0 - exp(-age * 1.8));
  float x = d - front + wob * (0.5 + 1.5 * age);
  // La onda se ensancha y se calma con la edad; al final se apaga suave.
  float width = 14.0 / (1.0 + age * 2.0);
  float fade = 1.0 - smoothstep(0.8, 1.15, age);
  float env = exp(-x * x * width) * exp(-age * 2.0) * s * fade;
  float k = 18.0;
  float w = sin(x * k) * env;
  float dw = (k * cos(x * k) - 2.0 * width * x * sin(x * k)) * env;
  return vec4(w, dv / d * dw, env);
}

// Estela completa: mezcla suave de los segmentos ponderada por su fuerza
// (sin cortes donde un segmento le gana a otro).
vec4 wake(vec2 p, float t) {
  // Turbulencia: el agua no responde igual en todos lados.
  float wob = (noise(p * 4.0 + vec2(t * 0.7, -t * 0.5)) - 0.5) * 0.08;
  vec4 acc = vec4(0.0);
  vec4 c;
  c = wakeSeg(p, uT0, uT1, wob); acc += vec4(c.xyz * c.w, c.w);
  c = wakeSeg(p, uT1, uT2, wob); acc += vec4(c.xyz * c.w, c.w);
  c = wakeSeg(p, uT2, uT3, wob); acc += vec4(c.xyz * c.w, c.w);
  c = wakeSeg(p, uT3, uT4, wob); acc += vec4(c.xyz * c.w, c.w);
  c = wakeSeg(p, uT4, uT5, wob); acc += vec4(c.xyz * c.w, c.w);
  c = wakeSeg(p, uT5, uT6, wob); acc += vec4(c.xyz * c.w, c.w);
  c = wakeSeg(p, uT6, uT7, wob); acc += vec4(c.xyz * c.w, c.w);
  c = wakeSeg(p, uT7, uT8, wob); acc += vec4(c.xyz * c.w, c.w);
  c = wakeSeg(p, uT8, uT9, wob); acc += vec4(c.xyz * c.w, c.w);
  c = wakeSeg(p, uT9, uT10, wob); acc += vec4(c.xyz * c.w, c.w);
  c = wakeSeg(p, uT10, uT11, wob); acc += vec4(c.xyz * c.w, c.w);
  if (acc.w < 1e-4) return vec4(0.0);
  vec3 v = acc.xyz / acc.w;
  // Fuerza variable a lo largo del trazo: unas partes marcan más que otras.
  float vary = 0.65 + 0.7 * noise(p * 2.3 - t * 0.2);
  return vec4(v * vary, acc.w);
}

// Oleaje base (barato: dos octavas).
float swell(vec2 p, float t) {
  return noise(p * 1.4 + vec2(t * 0.06, -t * 0.04)) * 0.45 +
         noise(p * 3.2 - vec2(t * 0.09, t * 0.05)) * 0.15;
}

void main() {
  vec2 frag = FlutterFragCoord().xy;
  vec2 uv = frag / uSize;
  aspect = uSize.x / uSize.y;
  vec2 p = (uv - 0.5) * vec2(aspect, 1.0) * 1.7;
  float t = uTime;

  // Normal de la superficie: oleaje por diferencias finitas y estela con su
  // gradiente analítico (una sola pasada por los segmentos).
  float e = 0.006;
  float h0 = swell(p, t);
  vec2 n = vec2(swell(p + vec2(e, 0.0), t) - h0,
                swell(p + vec2(0.0, e), t) - h0) / e;
  vec4 wk = wake(p, t);
  vec2 nw = wk.yz * 0.12;
  // Tope suave: la estela dobla la luz, pero no la "rasga".
  nw /= 1.0 + length(nw) * 0.35;

  // La luz del fondo se ve desviada por la superficie (refracción).
  vec2 q = p + n * 0.03 + nw * 0.045;
  // El reflejo toma solo parte de la estela: evita barras blancas.
  n += nw * 0.4;
  float c = caustic(q, t);

  // Profundidad: zonas un poco más hondas, muy suaves.
  float depth = noise(p * 0.6 + vec2(t * 0.01, 0.0));

  // Paleta Smart Hydro llevada a agua.
  vec3 navy = vec3(0.098, 0.212, 0.396);    // #193665
  vec3 blue = vec3(0.176, 0.373, 0.682);    // #2D5FAE
  vec3 lime = vec3(0.839, 0.859, 0.071);    // #D6DB12
  vec3 shallow = vec3(0.56, 0.77, 0.85);
  vec3 sea = vec3(0.24, 0.52, 0.66);

  vec3 baseLight = mix(vec3(0.945, 0.965, 0.973), vec3(0.905, 0.945, 0.960), uv.y);
  vec3 baseDark = mix(vec3(0.035, 0.090, 0.110), vec3(0.020, 0.060, 0.080), uv.y);
  vec3 base = mix(baseLight, baseDark, uDark);

  vec3 waterLight = mix(shallow, sea, smoothstep(0.35, 0.8, depth));
  waterLight = mix(waterLight, blue, smoothstep(0.6, 0.9, depth) * 0.25);
  vec3 waterDark = mix(vec3(0.05, 0.16, 0.21), navy * 0.6, smoothstep(0.3, 0.8, depth));
  vec3 water = mix(waterLight, waterDark, uDark);

  float tint = mix(0.36, 0.75, uDark) * uIntensity;
  vec3 col = mix(base, water, tint);

  // Cáusticas: luz blanca apenas teñida de lima.
  vec3 light = mix(vec3(1.0), lime, 0.04);
  light = mix(light, vec3(0.55, 0.80, 0.86), uDark);
  col = mix(col, light, c * mix(0.40, 0.30, uDark) * uIntensity);

  // Las crestas de la estela atrapan un poco de luz.
  col = mix(col, light, smoothstep(0.0, 1.0, wk.x) * 0.07 * uIntensity);

  // Brillo especular donde la superficie se inclina hacia la luz.
  vec3 nn = normalize(vec3(-n * 0.9, 1.0));
  float spec = pow(max(dot(nn, normalize(vec3(-0.4, 0.5, 1.0))), 0.0), 22.0);
  col += spec * 0.06 * uIntensity * (1.0 - 0.5 * uDark);

  // Viñeta: el borde se calma para que el contenido respire.
  float vig = smoothstep(1.35, 0.35, length((uv - 0.5) * vec2(aspect, 1.0)));
  col = mix(base, col, 0.75 + 0.25 * vig);

  fragColor = vec4(col, 1.0);
}
