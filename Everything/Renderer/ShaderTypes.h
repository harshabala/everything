#ifndef ShaderTypes_h
#define ShaderTypes_h

#include <simd/simd.h>

typedef struct {
    simd_float4 position;
    simd_float4 color;
    simd_float2 texCoord;
    simd_float3 normal;
} Vertex;

typedef struct {
    simd_float4x4 modelMatrix;
    simd_float4x4 viewMatrix;
    simd_float4x4 projectionMatrix;
    simd_float4x4 normalMatrix;
    float time;
    float exposure;
    float bloomIntensity;
    float starTwinkleSpeed;
} Uniforms;

typedef struct {
    simd_float3 position;
    float magnitude;
    float colorTemperature;
    float size;
} StarData;

typedef struct {
    simd_float3 position;
    float mass;
    float radius;
    int bodyType; // 0=star, 1=planet, 2=moon, 3=satellite, 4=blackhole, 5=comet
    simd_float4 surfaceColor;
} CelestialBodyData;

typedef struct {
    simd_float3 position;
    float sunRadius;
    float coronaIntensity;
    float granulationScale;
    float prominenceActivity;
    float solarCyclePhase;
} SunUniforms;

typedef struct {
    simd_float3 position;
    float mass;
    float spinParameter; // Kerr parameter
    float accretionRate;
} BlackHoleUniforms;

#endif