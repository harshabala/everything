import MetalKit
import simd

struct Uniforms {
    var modelMatrix: simd_float4x4
    var viewMatrix: simd_float4x4
    var projectionMatrix: simd_float4x4
    var normalMatrix: simd_float4x4
    var time: Float
    var exposure: Float
    var bloomIntensity: Float
    var starTwinkleSpeed: Float
    var cameraPosition: SIMD3<Float>
}

struct ShaderLibrary {
    let library: MTLLibrary
    let device: MTLDevice

    init(device: MTLDevice) {
        self.device = device
        do {
            library = try device.makeLibrary(source: ShaderLibrary.combinedSource, options: nil)
        } catch {
            fatalError("Failed to compile Metal shader library: \(error)")
        }
    }

    func makeFunction(name: String) -> MTLFunction {
        guard let fn = library.makeFunction(name: name) else {
            fatalError("Shader function '\(name)' not found in library")
        }
        return fn
    }

    static let combinedSource = """
    #include <metal_stdlib>
    using namespace metal;

    struct Vertex {
        float4 position;
        float4 color;
        float2 texCoord;
        float3 normal;
    };

    typedef struct {
        float4x4 modelMatrix;
        float4x4 viewMatrix;
        float4x4 projectionMatrix;
        float4x4 normalMatrix;
        float time;
        float exposure;
        float bloomIntensity;
        float starTwinkleSpeed;
    } Uniforms;

    typedef struct {
        float3 position;
        float magnitude;
        float colorTemperature;
        float size;
    } StarData;

    struct PassThroughVertexOut {
        float4 position [[position]];
        float4 color;
        float2 texCoord;
        float3 normal;
    };

    float3 blackbodyColor(float temperature) {
        float t = clamp(temperature, 1000.0, 40000.0) / 100.0;
        float r, g, b;
        if (t <= 66.0) {
            r = 1.0;
        } else {
            r = 329.698727446 * pow(t - 60.0, -0.1332047592);
            r = clamp(r / 255.0, 0.0, 1.0);
        }
        if (t <= 66.0) {
            g = 99.4708025861 * log(t) - 161.1195681661;
            g = clamp(g / 255.0, 0.0, 1.0);
        } else {
            g = 288.1221695283 * pow(t - 60.0, -0.0755148492);
            g = clamp(g / 255.0, 0.0, 1.0);
        }
        if (t >= 66.0) {
            b = 1.0;
        } else if (t <= 19.0) {
            b = 0.0;
        } else {
            b = 138.5177312231 * log(t - 10.0) - 305.0447927307;
            b = clamp(b / 255.0, 0.0, 1.0);
        }
        return float3(r, g, b);
    }

    float hash(float3 p) {
        float h = dot(p, float3(127.1, 311.7, 74.7));
        return fract(sin(h) * 43758.5453123);
    }

    struct StarVertexOut {
        float4 position [[position]];
        float pointSize [[point_size]];
        float4 color;
        float magnitude;
        float3 worldPos;
    };

    vertex StarVertexOut star_vertex_new(uint vid [[vertex_id]],
                                           constant StarData* starData [[buffer(0)]],
                                           constant Uniforms &uniforms [[buffer(1)]]) {
        StarVertexOut out;
        StarData star = starData[vid];
        float4 worldPos = float4(star.position, 1.0);
        float4 viewPos = uniforms.viewMatrix * worldPos;
        float4 clipPos = uniforms.projectionMatrix * viewPos;
        out.position = clipPos;
        float distance = length(viewPos.xyz);
        float apparentBrightness = star.size * pow(10.0, -star.magnitude / 2.5) / max(distance, 0.1);
        out.pointSize = clamp(apparentBrightness, 1.0, 20.0);
        float3 rgb = blackbodyColor(star.colorTemperature);
        out.color = float4(rgb, 1.0);
        out.magnitude = star.magnitude;
        out.worldPos = star.position;
        return out;
    }

    fragment float4 star_fragment_new(StarVertexOut in [[stage_in]],
                                       float2 pointCoord [[point_coord]],
                                       constant Uniforms &uniforms [[buffer(0)]]) {
        float2 coord = pointCoord * 2.0 - 1.0;
        float intensity = exp(-dot(coord, coord) * 4.0);
        float twinkle = 0.8 + 0.2 * sin(uniforms.time * uniforms.starTwinkleSpeed + hash(in.worldPos) * 13.7);
        return float4(in.color.rgb * intensity * twinkle, intensity * twinkle);
    }

    struct SkyboxVertexOut {
        float4 position [[position]];
        float3 direction;
    };

    vertex SkyboxVertexOut skybox_vertex(uint vid [[vertex_id]],
                                          constant float3* positions [[buffer(0)]],
                                          constant Uniforms &uniforms [[buffer(1)]]) {
        SkyboxVertexOut out;
        float3 pos = positions[vid];
        float4x4 rotView = uniforms.viewMatrix;
        rotView.columns[3] = float4(0, 0, 0, 1);
        out.position = uniforms.projectionMatrix * rotView * float4(pos, 1.0);
        out.position.z = out.position.w;
        out.direction = pos;
        return out;
    }

    fragment float4 skybox_fragment(SkyboxVertexOut in [[stage_in]],
                                     texturecube<float, access::sample> cubeMap [[texture(0)]]) {
        float3 dir = normalize(in.direction);
        float4 color = cubeMap.sample(filter::linear, dir);
        return color;
    }

    vertex PassThroughVertexOut star_vertex(uint vid [[vertex_id]],
                                             constant Uniforms &uniforms [[buffer(0)]]) {
        PassThroughVertexOut out;
        out.position = float4(0, 0, 0, 1);
        out.color = float4(1, 1, 1, 1);
        out.texCoord = float2(0, 0);
        out.normal = float3(0, 1, 0);
        return out;
    }

    fragment float4 star_fragment(PassThroughVertexOut in [[stage_in]]) {
        return float4(1, 1, 1, 1);
    }

    vertex PassThroughVertexOut planet_vertex(uint vid [[vertex_id]],
                                               constant Uniforms &uniforms [[buffer(0)]]) {
        PassThroughVertexOut out;
        out.position = float4(0, 0, 0, 1);
        out.color = float4(0.5, 0.7, 1.0, 1);
        out.texCoord = float2(0, 0);
        out.normal = float3(0, 1, 0);
        return out;
    }

    fragment float4 planet_fragment(PassThroughVertexOut in [[stage_in]]) {
        return float4(0.5, 0.7, 1.0, 1);
    }

    vertex PassThroughVertexOut sun_vertex(uint vid [[vertex_id]],
                                            constant Uniforms &uniforms [[buffer(0)]]) {
        PassThroughVertexOut out;
        out.position = float4(0, 0, 0, 1);
        out.color = float4(1, 0.9, 0.3, 1);
        out.texCoord = float2(0, 0);
        out.normal = float3(0, 1, 0);
        return out;
    }

    fragment float4 sun_fragment(PassThroughVertexOut in [[stage_in]]) {
        return float4(1, 0.9, 0.3, 1);
    }

    vertex PassThroughVertexOut satellite_vertex_stub(uint vid [[vertex_id]],
                                                      constant Uniforms &uniforms [[buffer(0)]]) {
        PassThroughVertexOut out;
        out.position = float4(0, 0, 0, 1);
        out.color = float4(0.8, 0.8, 0.8, 1);
        out.texCoord = float2(0, 0);
        out.normal = float3(0, 1, 0);
        return out;
    }

    fragment float4 satellite_fragment_stub(PassThroughVertexOut in [[stage_in]]) {
        return float4(0.8, 0.8, 0.8, 1);
    }

    vertex PassThroughVertexOut blackhole_vertex(uint vid [[vertex_id]],
                                                  constant Uniforms &uniforms [[buffer(0)]]) {
        PassThroughVertexOut out;
        out.position = float4(0, 0, 0, 1);
        out.color = float4(0, 0, 0, 1);
        out.texCoord = float2(0, 0);
        out.normal = float3(0, 1, 0);
        return out;
    }

    fragment float4 blackhole_fragment(PassThroughVertexOut in [[stage_in]]) {
        return float4(0, 0, 0, 1);
    }

    vertex PassThroughVertexOut comet_vertex(uint vid [[vertex_id]],
                                              constant Uniforms &uniforms [[buffer(0)]]) {
        PassThroughVertexOut out;
        out.position = float4(0, 0, 0, 1);
        out.color = float4(0.6, 0.8, 1.0, 1);
        out.texCoord = float2(0, 0);
        out.normal = float3(0, 1, 0);
        return out;
    }

    fragment float4 comet_fragment(PassThroughVertexOut in [[stage_in]]) {
        return float4(0.6, 0.8, 1.0, 1);
    }

    vertex PassThroughVertexOut postprocess_vertex(uint vid [[vertex_id]],
                                                    constant Uniforms &uniforms [[buffer(0)]]) {
        float2 positions[6] = {
            float2(-1, -1), float2(1, -1), float2(-1, 1),
            float2(-1, 1), float2(1, -1), float2(1, 1)
        };
        float2 uvs[6] = {
            float2(0, 1), float2(1, 1), float2(0, 0),
            float2(0, 0), float2(1, 1), float2(1, 0)
        };
        PassThroughVertexOut out;
        out.position = float4(positions[vid], 0, 1);
        out.color = float4(1, 1, 1, 1);
        out.texCoord = uvs[vid];
        out.normal = float3(0, 0, 1);
        return out;
    }

    fragment float4 postprocess_fragment(PassThroughVertexOut in [[stage_in]]) {
        return in.color;
    }

    vertex PassThroughVertexOut bloom_vertex(uint vid [[vertex_id]],
                                              constant Uniforms &uniforms [[buffer(0)]]) {
        float2 positions[6] = {
            float2(-1, -1), float2(1, -1), float2(-1, 1),
            float2(-1, 1), float2(1, -1), float2(1, 1)
        };
        float2 uvs[6] = {
            float2(0, 1), float2(1, 1), float2(0, 0),
            float2(0, 0), float2(1, 1), float2(1, 0)
        };
        PassThroughVertexOut out;
        out.position = float4(positions[vid], 0, 1);
        out.color = float4(1, 1, 1, 1);
        out.texCoord = uvs[vid];
        out.normal = float3(0, 0, 1);
        return out;
    }

    fragment float4 bloom_fragment(PassThroughVertexOut in [[stage_in]]) {
        return in.color;
    }

    // --- Celestial Body Shaders ---

    typedef struct {
        float3 position;
        float mass;
        float radius;
        int bodyType;
        float4 surfaceColor;
    } CelestialBodyData;

    struct CelestialVertexOut {
        float4 position [[position]];
        float4 color;
        float2 texCoord;
        float3 normal;
        float3 worldPos;
        float3 viewDir;
    };

    vertex CelestialVertexOut celestial_vertex(uint vid [[vertex_id]],
                                                constant Vertex* vertices [[buffer(0)]],
                                                constant Uniforms &uniforms [[buffer(1)]],
                                                constant CelestialBodyData &body [[buffer(2)]]) {
        CelestialVertexOut out;
        Vertex v = vertices[vid];
        float4 worldPos = uniforms.modelMatrix * v.position;
        float4 viewPos = uniforms.viewMatrix * worldPos;
        float4 clipPos = uniforms.projectionMatrix * viewPos;
        out.position = clipPos;
        out.color = body.surfaceColor;
        out.texCoord = v.texCoord;
        out.normal = (uniforms.normalMatrix * float4(v.normal, 0.0)).xyz;
        out.worldPos = worldPos.xyz;
        float4 invView = uniforms.viewMatrix * float4(0, 0, 0, 1);
        out.viewDir = normalize(invView.xyz - worldPos.xyz);
        return out;
    }

    fragment float4 celestial_fragment(CelestialVertexOut in [[stage_in]],
                                        texture2d<float, access::sample> albedoTexture [[texture(0)]],
                                        constant Uniforms &uniforms [[buffer(0)]],
                                        constant CelestialBodyData &body [[buffer(1)]],
                                        constant int &hasTexture [[buffer(2)]],
                                        constant float4 &sunDirectionParam [[buffer(3)]]) {
        float3 albedo;
        if (hasTexture != 0) {
            constexpr sampler textureSampler(filter::linear, address::repeat);
            albedo = albedoTexture.sample(textureSampler, in.texCoord).rgb;
        } else {
            albedo = body.surfaceColor.rgb;
        }

        float3 N = normalize(in.normal);
        float3 L = normalize(sunDirectionParam.xyz);
        float3 V = normalize(in.viewDir);

        // Lambertian diffuse with very low ambient (space is dark)
        float NdotL = max(dot(N, L), 0.0);
        float ambient = 0.02;
        float3 diffuse = albedo * NdotL;

        // Blinn-Phong specular with configurable roughness
        float roughness = 0.6;
        float shininess = max((1.0 - roughness) * 128.0, 4.0);
        float3 H = normalize(L + V);
        float NdotH = max(dot(N, H), 0.0);
        float3 specular = float3(0.04) * pow(NdotH, shininess);

        // Schlick's Fresnel approximation for rim lighting (view-dependent)
        float NdotV = max(dot(N, V), 0.0);
        float F0 = 0.04;
        float fresnel = F0 + (1.0 - F0) * pow(1.0 - NdotV, 5.0);
        float3 rimColor = float3(0.3, 0.5, 1.0);
        float3 rim = fresnel * rimColor * 0.12;

        // Night side stays dark: ambient only, no specular on dark side
        float3 finalColor = albedo * ambient + diffuse + specular * NdotL + rim;

        return float4(finalColor, 1.0);
    }

    // --- Atmosphere Shaders ---

    struct AtmosphereUniforms {
        float4x4 modelMatrix;
        float4x4 viewMatrix;
        float4x4 projectionMatrix;
        float4x4 normalMatrix;
        float time;
        float exposure;
        float bloomIntensity;
        float starTwinkleSpeed;
        float planetRadius;
        float atmosphereRadius;
        float rayleighR;
        float rayleighG;
        float rayleighB;
        float mieCoefficient;
        float3 sunDirection;
        float pad1;
        float3 cameraPosition;
        float pad2;
    };

    struct AtmosphereVertexOut {
        float4 position [[position]];
        float3 worldPos;
        float3 normal;
        float3 viewDir;
    };

    vertex AtmosphereVertexOut atmosphere_vertex(uint vid [[vertex_id]],
                                                   constant Vertex* vertices [[buffer(0)]],
                                                   constant AtmosphereUniforms &atmo [[buffer(1)]]) {
        AtmosphereVertexOut out;
        Vertex v = vertices[vid];
        float4 worldPos = atmo.modelMatrix * v.position;
        float4 viewPos = atmo.viewMatrix * worldPos;
        float4 clipPos = atmo.projectionMatrix * viewPos;
        out.position = clipPos;
        out.worldPos = worldPos.xyz;
        out.normal = (atmo.normalMatrix * float4(v.normal, 0.0)).xyz;
        out.viewDir = atmo.cameraPosition - worldPos.xyz;
        return out;
    }

    fragment float4 atmosphere_fragment(AtmosphereVertexOut in [[stage_in]],
                                           constant AtmosphereUniforms &atmo [[buffer(0)]]) {
        float3 rayOrigin = atmo.cameraPosition;
        float3 rayDir = normalize(in.worldPos - rayOrigin);
        float3 planetCenter = float3(0, 0, 0);

        float outerRadius = atmo.atmosphereRadius;
        float innerRadius = atmo.planetRadius;

        float3 offset = rayOrigin - planetCenter;
        float b = dot(offset, rayDir);
        float c = dot(offset, offset) - outerRadius * outerRadius;
        float disc = b * b - c;
        if (disc < 0.0) return float4(0, 0, 0, 0);

        float tNear = -b - sqrt(disc);
        float tFar = -b + sqrt(disc);

        float tInnerNear = 0.0;
        float bInner = dot(offset, rayDir);
        float cInner = dot(offset, offset) - innerRadius * innerRadius;
        float discInner = bInner * bInner - cInner;
        float tEntry = max(tNear, 0.0);

        float tExit = tFar;
        if (discInner >= 0.0) {
            float tInnerNear2 = -bInner - sqrt(discInner);
            float tInnerFar = -bInner + sqrt(discInner);
            if (tInnerNear2 > tEntry) tExit = min(tExit, tInnerNear2);
        }

        if (tEntry >= tExit) return float4(0, 0, 0, 0);

        float3 L = normalize(atmo.sunDirection);
        float3 rayleigh = float3(atmo.rayleighR, atmo.rayleighG, atmo.rayleighB);
        float mieCoeff = atmo.mieCoefficient;

        float3 accumulatedRayleigh = float3(0, 0, 0);
        float3 accumulatedMie = float3(0, 0, 0);
        float accumulatedOpticalDepth = 0.0;

        int steps = 16;
        float stepSize = (tExit - tEntry) / float(steps);

        float scaleHeight = (outerRadius - innerRadius) * 0.25;

        for (int i = 0; i < steps; i++) {
            float t = tEntry + (float(i) + 0.5) * stepSize;
            float3 samplePos = rayOrigin + rayDir * t;
            float height = length(samplePos - planetCenter) - innerRadius;

            if (height < 0.0) continue;

            float density = exp(-max(height, 0.0) / max(scaleHeight, 0.001));

            float3 sunRayOrigin = samplePos;
            float sB = dot(sunRayOrigin - planetCenter, L);
            float sC = dot(sunRayOrigin - planetCenter, sunRayOrigin - planetCenter) - outerRadius * outerRadius;
            float sunDist = sB * sB - sC;
            float sunOpticalDepth = 0.0;
            if (sunDist > 0.0) {
                float sunT = min(sqrt(sunDist), length(samplePos - planetCenter) - innerRadius);
                float sunH = sunT / max(scaleHeight, 0.001);
                sunOpticalDepth = exp(-sunH) * stepSize;
            }

            float viewOpticalDepth = exp(-max(height, 0.0) / max(scaleHeight, 0.001)) * stepSize;
            float transmittance = exp(-accumulatedOpticalDepth);
            float3 scattering = rayleigh * density * stepSize * transmittance;
            float mieScattering = mieCoeff * density * stepSize * transmittance;

            accumulatedRayleigh += scattering * max(dot(L, L), 0.0);
            accumulatedMie += float3(mieScattering) * pow(max(dot(rayDir, L), 0.0), 8.0) * 2.0;

            accumulatedOpticalDepth += viewOpticalDepth;
        }

        float3 atmosphereColor = accumulatedRayleigh + accumulatedMie;
        float alpha = clamp(1.0 - exp(-accumulatedOpticalDepth), 0.0, 0.85);

        return float4(atmosphereColor * alpha, alpha);
    }

    // --- Sun Shaders ---

    typedef struct {
        float3 position;
        float sunRadius;
        float coronaIntensity;
        float granulationScale;
        float prominenceActivity;
        float solarCyclePhase;
        float time;
        float pad0;
        float pad1;
        float pad2;
    } SunSurfaceFragmentUniforms;

    struct SunSurfaceVertexOut {
        float4 position [[position]];
        float3 worldPos;
        float3 normal;
        float2 texCoord;
        float3 viewDir;
    };

    float voronoi3D(float3 p, float time) {
        float3 ip = floor(p);
        float3 fp = fract(p);
        float minDist = 10.0;
        float secondDist = 10.0;

        for (int x = -1; x <= 1; x++) {
            for (int y = -1; y <= 1; y++) {
                for (int z = -1; z <= 1; z++) {
                    float3 neighbor = float3(float(x), float(y), float(z));
                    float3 point = ip + neighbor;
                    float3 cellCenter = float3(
                        hash(point),
                        hash(point + float3(37.0, 0.0, 0.0)),
                        hash(point + float3(0.0, 37.0, 0.0))
                    );
                    cellCenter = 0.5 + 0.5 * sin(time * 0.05 + 6.2831 * cellCenter);
                    float3 diff = neighbor + cellCenter - fp;
                    float d = length(diff);
                    if (d < minDist) {
                        secondDist = minDist;
                        minDist = d;
                    }
                }
            }
        }
        return secondDist - minDist;
    }

    float fbm(float3 p, float time) {
        float value = 0.0;
        float amplitude = 0.5;
        float frequency = 1.0;
        for (int i = 0; i < 5; i++) {
            value += amplitude * voronoi3D(p * frequency + time * 0.01, time);
            amplitude *= 0.5;
            frequency *= 2.0;
        }
        return value;
    }

    vertex SunSurfaceVertexOut sun_surface_vertex(uint vid [[vertex_id]],
                                                    constant Vertex* vertices [[buffer(0)]],
                                                    constant Uniforms &uniforms [[buffer(1)]],
                                                    constant SunSurfaceFragmentUniforms &sunData [[buffer(2)]]) {
        SunSurfaceVertexOut out;
        Vertex v = vertices[vid];
        float4 worldPos = uniforms.modelMatrix * v.position;
        float4 viewPos = uniforms.viewMatrix * worldPos;
        float4 clipPos = uniforms.projectionMatrix * viewPos;
        out.position = clipPos;
        out.worldPos = worldPos.xyz;
        out.normal = (uniforms.normalMatrix * float4(v.normal, 0.0)).xyz;
        out.texCoord = v.texCoord;
        float3 camPos = float3(uniforms.viewMatrix[3].x, uniforms.viewMatrix[3].y, uniforms.viewMatrix[3].z);
        float4 invView = uniforms.viewMatrix * float4(0, 0, 0, 1);
        out.viewDir = normalize(worldPos.xyz - invView.xyz);
        return out;
    }

    fragment float4 sun_surface_fragment(SunSurfaceVertexOut in [[stage_in]],
                                          constant Uniforms &uniforms [[buffer(0)]],
                                          constant SunSurfaceFragmentUniforms &sunData [[buffer(1)]]) {
        float3 N = normalize(in.normal);
        float3 V = normalize(-in.viewDir);
        float3 worldPos = in.worldPos;

        float NdotV = max(dot(N, V), 0.0);
        float limbDarkening = pow(NdotV, 0.4);

        float3 surfacePos = normalize(worldPos - sunData.position);
        float scale = sunData.granulationScale;
        float3 scaledPos = surfacePos * scale * 20.0;

        float voronoiLarge = voronoi3D(scaledPos * 0.5, sunData.time);
        float voronoiMedium = voronoi3D(scaledPos * 1.0, sunData.time);
        float voronoiFine = voronoi3D(scaledPos * 2.0, sunData.time);

        float granulation = 0.0;
        granulation += (1.0 - voronoiLarge) * 0.5;
        granulation += (1.0 - voronoiMedium) * 0.3;
        granulation += (1.0 - voronoiFine) * 0.2;
        granulation = clamp(granulation, 0.0, 1.0);

        float3 brightCell = float3(1.0, 0.95, 0.8);
        float3 darkLane = float3(0.8, 0.5, 0.2);
        float3 granColor = mix(darkLane, brightCell, granulation);

        float spotCount = floor(sunData.solarCyclePhase * 3.0 + 1.0);
        float spotMask = 1.0;
        for (int i = 0; i < 3; i++) {
            if (i >= spotCount) break;
            float angle = float(i) * 2.094 + sunData.solarCyclePhase * 6.2831;
            float lat = sin(sunData.solarCyclePhase * 1.5 + float(i) * 0.7) * 0.4;
            float3 spotPos = float3(cos(angle) * cos(lat), sin(lat), sin(angle) * cos(lat));
            float distToSpot = distance(surfacePos, spotPos);
            float umbra = 1.0 - smoothstep(0.0, 0.03, distToSpot);
            float penumbra = 1.0 - smoothstep(0.03, 0.08, distToSpot);
            float3 umbraColor = float3(0.2, 0.1, 0.05);
            float3 penumbraColor = mix(umbraColor, granColor, 0.5);
            spotMask *= (1.0 - umbra);
            granColor = mix(granColor, penumbraColor, penumbra * 0.6);
        }
        granColor *= spotMask;

        float3 baseColor = granColor * limbDarkening;

        float emission = 8.0 * limbDarkening + 2.0;
        float3 finalColor = baseColor * emission;

        return float4(finalColor, 1.0);
    }

    // Subsurface glow pass
    vertex SunSurfaceVertexOut sun_subsurface_vertex(uint vid [[vertex_id]],
                                                      constant Vertex* vertices [[buffer(0)]],
                                                      constant Uniforms &uniforms [[buffer(1)]],
                                                      constant SunSurfaceFragmentUniforms &sunData [[buffer(2)]]) {
        SunSurfaceVertexOut out;
        Vertex v = vertices[vid];
        float4 worldPos = uniforms.modelMatrix * v.position;
        float4 viewPos = uniforms.viewMatrix * worldPos;
        float4 clipPos = uniforms.projectionMatrix * viewPos;
        out.position = clipPos;
        out.worldPos = worldPos.xyz;
        out.normal = (uniforms.normalMatrix * float4(v.normal, 0.0)).xyz;
        out.texCoord = v.texCoord;
        float4 invView = uniforms.viewMatrix * float4(0, 0, 0, 1);
        out.viewDir = normalize(worldPos.xyz - invView.xyz);
        return out;
    }

    fragment float4 sun_subsurface_fragment(SunSurfaceVertexOut in [[stage_in]],
                                               constant Uniforms &uniforms [[buffer(0)]],
                                               constant SunSurfaceFragmentUniforms &sunData [[buffer(1)]]) {
        float3 N = normalize(in.normal);
        float3 V = normalize(-in.viewDir);
        float NdotV = max(dot(N, V), 0.0);

        float3 surfacePos = normalize(in.worldPos - sunData.position);
        float noise = fbm(surfacePos * 3.0, sunData.time);

        float glow = pow(NdotV, 0.3) * 1.5;
        float3 furnaceColor = float3(1.0, 0.85, 0.5) * glow;

        furnaceColor *= (0.7 + 0.3 * noise);

        return float4(furnaceColor, 0.4);
    }

    // Corona raymarching pass
    struct CoronaVertexOut {
        float4 position [[position]];
        float2 texCoord;
    };

    typedef struct {
        float4x4 viewMatrix;
        float4x4 projectionMatrix;
        float4x4 invProjection;
        float3 sunPosition;
        float sunRadius;
        float coronaIntensity;
        float time;
        float pad0;
        float pad1;
    } CoronaUniforms;

    vertex CoronaVertexOut sun_corona_vertex(uint vid [[vertex_id]],
                                               constant CoronaUniforms &corona [[buffer(0)]]) {
        float2 positions2D[6] = {
            float2(-1, -1), float2(1, -1), float2(-1, 1),
            float2(-1, 1), float2(1, -1), float2(1, 1)
        };
        float2 uvs[6] = {
            float2(0, 0), float2(1, 0), float2(0, 1),
            float2(0, 1), float2(1, 0), float2(1, 1)
        };
        CoronaVertexOut out;
        out.position = float4(positions2D[vid], 0.5, 1.0);
        out.texCoord = uvs[vid];
        return out;
    }

    float coronaFbm(float3 p, float time) {
        float value = 0.0;
        float amplitude = 0.5;
        for (int i = 0; i < 4; i++) {
            value += amplitude * sin(dot(p, float3(1.7, 2.3, 3.1)) + time * 0.01 * float(i + 1));
            p *= 2.0;
            amplitude *= 0.5;
        }
        return value;
    }

    fragment float4 sun_corona_fragment(CoronaVertexOut in [[stage_in]],
                                          constant CoronaUniforms &corona [[buffer(0)]]) {
        float2 uv = in.texCoord * 2.0 - 1.0;

        float4x4 invProj = corona.invProjection;

        float4 rayClipNear = invProj * float4(uv, 0.0, 1.0);
        float3 rayDir = normalize(rayClipNear.xyz / rayClipNear.w);

        float4x4 invView = corona.viewMatrix;
        float3 camPos = float3(invView[3].x, invView[3].y, invView[3].z);

        float3 worldRayDir = normalize((invView * float4(rayDir, 0.0)).xyz);

        float3 toSun = corona.sunPosition - camPos;
        float distToSun = length(toSun);
        float3 sunDir = toSun / max(distToSun, 0.001);

        float closest = dot(toSun, worldRayDir);
        float3 closestPoint = camPos + worldRayDir * closest;
        float minDist = length(closestPoint - corona.sunPosition);

        float maxCoronaR = corona.sunRadius * 5.0;
        if (minDist > maxCoronaR) {
            return float4(0, 0, 0, 0);
        }

        float3 accumColor = float3(0, 0, 0);
        float accumAlpha = 0.0;

        if (closest > 0.0) {
            float stepSize = max(closest * 0.03, corona.sunRadius * 0.3);
            float3 rayStart = camPos + worldRayDir * max(closest - maxCoronaR, 0.1);

            for (int i = 0; i < 32 && accumAlpha < 0.95; i++) {
                float3 samplePos = rayStart + worldRayDir * (float(i) * stepSize);
                float3 toSample = samplePos - corona.sunPosition;
                float distSample = length(toSample);

                if (distSample < corona.sunRadius * 0.95) {
                    continue;
                }

                float density = corona.sunRadius * corona.sunRadius / (distSample * distSample);
                float noise = coronaFbm(samplePos * 0.5, corona.time) * 0.5 + 0.5;

                float angle = atan2(toSample.z, toSample.x);
                float streamer = abs(sin(angle * 4.0 + noise * 2.0));
                streamer = pow(streamer, 0.3);
                streamer = mix(0.15, 1.0, streamer);

                float heightFactor = density * streamer * noise;

                float3 white = float3(1.0, 1.0, 0.95);
                float3 paleYellow = float3(1.0, 0.9, 0.6);
                float3 paleGreen = float3(0.7, 0.9, 0.5);
                float t = clamp((distSample - corona.sunRadius) / (maxCoronaR - corona.sunRadius), 0.0, 1.0);
                float3 coronaColor = mix(white, mix(paleYellow, paleGreen, t), t);

                float intensity = heightFactor * corona.coronaIntensity;
                float alpha = clamp(intensity * 0.3, 0.0, 0.5);
                alpha *= exp(-t * 3.0);

                accumColor += coronaColor * intensity * (1.0 - accumAlpha);
                accumAlpha += alpha * (1.0 - accumAlpha);

                rayStart += worldRayDir * stepSize * 0.5;
            }
        }

        accumAlpha = clamp(accumAlpha, 0.0, 1.0);
        return float4(accumColor, accumAlpha);
    }

    // Prominence particle pass
    typedef struct {
        float3 position;
        float pad0;
        float3 velocity;
        float pad1;
        float lifetime;
        float maxLifetime;
        float size;
        float pad2;
    } ProminenceParticle;

    struct ProminenceVertexOut {
        float4 position [[position]];
        float pointSize [[point_size]];
        float4 color;
    };

    typedef struct {
        float4x4 viewMatrix;
        float4x4 projectionMatrix;
        float3 sunPosition;
        float sunRadius;
        float time;
    } ProminenceUniforms;

    vertex ProminenceVertexOut sun_prominence_vertex(uint vid [[vertex_id]],
                                                       constant ProminenceParticle* particles [[buffer(0)]],
                                                       constant ProminenceUniforms &prom [[buffer(1)]]) {
        ProminenceVertexOut out;
        ProminenceParticle p = particles[vid];

        float4 worldPos = float4(p.position, 1.0);
        float4 viewPos = prom.viewMatrix * worldPos;
        float4 clipPos = prom.projectionMatrix * viewPos;

        out.position = clipPos;

        float lifecycle = p.lifetime / max(p.maxLifetime, 0.001);
        float fadeIn = smoothstep(0.0, 0.1, lifecycle);
        float fadeOut = 1.0 - smoothstep(0.7, 1.0, lifecycle);
        float visibility = fadeIn * fadeOut;

        float distFromSurface = length(p.position - prom.sunPosition) - prom.sunRadius;
        float heightFade = exp(-distFromSurface / (prom.sunRadius * 0.5));

        float3 baseColor = float3(1.0, 0.3, 0.05);
        float3 hotColor = float3(1.0, 0.55, 0.2);
        float3 color = mix(hotColor, baseColor, lifecycle);
        color *= heightFade * visibility;

        float distance = length(viewPos.xyz);
        float sizeFactor = p.size * (1.0 + sin(lifecycle * 3.14159) * 0.5);
        out.pointSize = clamp(sizeFactor * 800.0 / max(distance, 0.1), 2.0, 40.0);
        out.color = float4(color, visibility * heightFade);

        return out;
    }

    fragment float4 sun_prominence_fragment(ProminenceVertexOut in [[stage_in]],
                                               float2 pointCoord [[point_coord]]) {
        float2 coord = pointCoord * 2.0 - 1.0;
        float dist = length(coord);
        float intensity = exp(-dist * dist * 3.0);
        float softEdge = smoothstep(1.0, 0.3, dist);
        return float4(in.color.rgb * intensity * softEdge, in.color.a * intensity * softEdge);
    }

    // --- Post-Process Shaders ---

    struct PostProcessVertexOut {
        float4 position [[position]];
        float2 texCoord;
    };

    vertex PostProcessVertexOut postprocess_quad_vertex(uint vid [[vertex_id]]) {
        float2 positions[6] = {
            float2(-1, -1), float2(1, -1), float2(-1, 1),
            float2(-1, 1), float2(1, -1), float2(1, 1)
        };
        float2 uvs[6] = {
            float2(0, 1), float2(1, 1), float2(0, 0),
            float2(0, 0), float2(1, 1), float2(1, 0)
        };
        PostProcessVertexOut out;
        out.position = float4(positions[vid], 0, 1);
        out.texCoord = uvs[vid];
        return out;
    }

    fragment float4 brightnessExtract_fragment(PostProcessVertexOut in [[stage_in]],
                                                 texture2d<float, access::sample> sourceTexture [[texture(0)]],
                                                 constant Uniforms &uniforms [[buffer(0)]]) {
        constexpr sampler s(filter::linear, address::clamp_to_edge);
        float4 color = sourceTexture.sample(s, in.texCoord);
        float threshold = 1.0;
        float softness = 0.5;
        float3 contribution = max(color.rgb - float3(threshold) + float3(softness), float3(0)) / float3(softness);
        return float4(contribution * color.rgb, 1.0);
    }

    fragment float4 gaussianBlur_fragment(PostProcessVertexOut in [[stage_in]],
                                           texture2d<float, access::sample> sourceTexture [[texture(0)]],
                                           constant Uniforms &uniforms [[buffer(0)]],
                                           constant float &blurRadius [[buffer(1)]],
                                           constant float2 &blurDirection [[buffer(2)]]) {
        constexpr sampler s(filter::linear, address::clamp_to_edge);
        float2 texSize = float2(sourceTexture.get_width(), sourceTexture.get_height());
        float2 texelSize = 1.0 / texSize;
        float sigma = blurRadius / 2.5;
        float3 result = float3(0);
        float weightSum = 0.0;
        float stepSize = max(1.0, floor(blurRadius / 32.0));
        int sampleCount = int(ceil(blurRadius / stepSize));
        for (int i = -sampleCount; i <= sampleCount; i++) {
            float offset = float(i) * stepSize;
            float weight = exp(-(offset * offset) / (2.0 * sigma * sigma));
            float2 uv = in.texCoord + offset * texelSize * blurDirection;
            result += sourceTexture.sample(s, uv).rgb * weight;
            weightSum += weight;
        }
        return float4(result / max(weightSum, 0.001), 1.0);
    }

    fragment float4 anamorphicBlur_fragment(PostProcessVertexOut in [[stage_in]],
                                              texture2d<float, access::sample> sourceTexture [[texture(0)]],
                                              constant Uniforms &uniforms [[buffer(0)]],
                                              constant float &blurRadius [[buffer(1)]]) {
        constexpr sampler s(filter::linear, address::clamp_to_edge);
        float2 texSize = float2(sourceTexture.get_width(), sourceTexture.get_height());
        float2 texelSize = 1.0 / texSize;
        float sigma = blurRadius / 2.5;
        float3 result = float3(0);
        float weightSum = 0.0;
        float stretchX = 2.35;
        float stepSize = max(1.0, floor(blurRadius / 32.0));
        int sampleCount = int(ceil(blurRadius / stepSize));
        for (int i = -sampleCount; i <= sampleCount; i++) {
            float offset = float(i) * stepSize;
            float weight = exp(-(offset * offset) / (2.0 * sigma * sigma));
            float x = offset * texelSize.x * stretchX;
            float2 uv = in.texCoord + float2(x, 0);
            result += sourceTexture.sample(s, uv).rgb * weight;
            weightSum += weight;
        }
        return float4(result / max(weightSum, 0.001), 1.0);
    }

    fragment float4 bloomComposite_fragment(PostProcessVertexOut in [[stage_in]],
                                              texture2d<float, access::sample> sourceTexture [[texture(0)]],
                                              texture2d<float, access::sample> tightBloom [[texture(1)]],
                                              texture2d<float, access::sample> wideBloom [[texture(2)]],
                                              texture2d<float, access::sample> ultraBloom [[texture(3)]],
                                              texture2d<float, access::sample> anamorphicBloom [[texture(4)]],
                                              constant Uniforms &uniforms [[buffer(0)]]) {
        constexpr sampler s(filter::linear, address::clamp_to_edge);
        float3 original = sourceTexture.sample(s, in.texCoord).rgb;
        float3 tight = tightBloom.sample(s, in.texCoord).rgb;
        float3 wide = wideBloom.sample(s, in.texCoord).rgb;
        float3 ultra = ultraBloom.sample(s, in.texCoord).rgb;
        float3 anamorphic = anamorphicBloom.sample(s, in.texCoord).rgb;
        float3 bloom = tight * 0.4 + wide * 0.3 + ultra * 0.2 + anamorphic * 0.15;
        bloom *= uniforms.bloomIntensity;
        return float4(original + bloom, 1.0);
    }

    fragment float4 tonemap_fragment(PostProcessVertexOut in [[stage_in]],
                                      texture2d<float, access::sample> sourceTexture [[texture(0)]],
                                      constant Uniforms &uniforms [[buffer(0)]]) {
        constexpr sampler s(filter::linear, address::clamp_to_edge);
        float3 color = sourceTexture.sample(s, in.texCoord).rgb;
        color *= uniforms.exposure;
        float3 x = color;
        float a = 2.51;
        float b = 0.03;
        float c = 2.43;
        float d = 0.59;
        float e = 0.14;
        float3 tonemapped = clamp((x * (a * x + b)) / (x * (c * x + d) + e), 0.0, 1.0);
        float3 gamma = pow(tonemapped, float3(1.0 / 2.2));
        return float4(gamma, 1.0);
    }

    // --- Ring Shaders ---

    struct RingVertexIn {
        float4 position [[attribute(0)]];
        float2 texCoord [[attribute(1)]];
    };

    struct RingVertexOut {
        float4 position [[position]];
        float2 texCoord;
        float3 worldPos;
        float3 viewDir;
    };

    vertex RingVertexOut ring_vertex(RingVertexIn in [[stage_in]],
                                      constant Uniforms &uniforms [[buffer(1)]]) {
        RingVertexOut out;
        float4 worldPos = uniforms.modelMatrix * in.position;
        float4 viewPos = uniforms.viewMatrix * worldPos;
        out.position = uniforms.projectionMatrix * viewPos;
        out.texCoord = in.texCoord;
        out.worldPos = worldPos.xyz;
        float4 invView = uniforms.viewMatrix * float4(0, 0, 0, 1);
        out.viewDir = normalize(worldPos.xyz - invView.xyz);
        return out;
    }

    fragment float4 ring_fragment(RingVertexOut in [[stage_in]],
                                   texture2d<float, access::sample> ringTexture [[texture(0)]],
                                   constant Uniforms &uniforms [[buffer(0)]],
                                   constant float3 &sunPosition [[buffer(2)]],
                                   constant float3 &planetPosition [[buffer(3)]],
                                   constant float &planetRadius [[buffer(4)]]) {
        constexpr sampler ringSampler(filter::linear, address::clamp_to_edge);
        float4 ringSample = ringTexture.sample(ringSampler, float2(in.texCoord.y, 0.5));

        float3 ringDir = normalize(in.worldPos);
        float3 L = normalize(sunPosition - in.worldPos);
        float sunDot = abs(dot(ringDir, L));

        float NdotL = mix(0.15, 1.0, sunDot);
        float3 finalColor = ringSample.rgb * NdotL;

        // Planet shadow on rings
        float3 fragPos = in.worldPos;
        float3 toSunVec = sunPosition - fragPos;
        float distToSun = length(toSunVec);
        float3 toSun = toSunVec / max(distToSun, 0.001);

        float3 toPlanet = planetPosition - fragPos;
        float t = dot(toPlanet, toSun);
        if (t > 0.0) {
            float3 closestPoint = fragPos + toSun * t;
            float distFromCenter = length(closestPoint - planetPosition);
            float penumbraWidth = planetRadius * 0.2;
            float shadowFactor = smoothstep(planetRadius - penumbraWidth, planetRadius + penumbraWidth, distFromCenter);
            finalColor *= shadowFactor;
        }

        float3 viewDir = normalize(in.viewDir);
        float viewAngle = abs(dot(float3(0, 1, 0), viewDir));
        float alphaFade = mix(ringSample.a * 0.3, ringSample.a, smoothstep(0.0, 0.3, viewAngle));

        return float4(finalColor, alphaFade);
    }

    // --- Orbit Line Shaders ---

    struct OrbitLineVertexIn {
        float3 position [[attribute(0)]];
        float4 color [[attribute(1)]];
    };

    struct OrbitLineVertexOut {
        float4 position [[position]];
        float4 color;
        float distance;
    };

    vertex OrbitLineVertexOut orbit_line_vertex(OrbitLineVertexIn in [[stage_in]],
                                                  constant Uniforms &uniforms [[buffer(1)]]) {
        OrbitLineVertexOut out;
        float4 worldPos = uniforms.modelMatrix * float4(in.position, 1.0);
        float4 viewPos = uniforms.viewMatrix * worldPos;
        out.position = uniforms.projectionMatrix * viewPos;
        out.color = in.color;
        out.distance = length(worldPos.xyz);
        return out;
    }

    fragment float4 orbit_line_fragment(OrbitLineVertexOut in [[stage_in]]) {
        float dashFreq = 30.0;
        float dashPattern = fract(in.distance * dashFreq);
        if (dashPattern > 0.5) {
            discard_fragment();
        }
        float edge = min(dashPattern, 0.5 - dashPattern);
        float antiAlias = smoothstep(0.0, 0.05, edge);
        return float4(in.color.rgb, in.color.a * antiAlias);
    }

    // === SATELLITE SHADERS ===
    struct SatelliteVertexIn {
        float4 position [[attribute(0)]];
        float4 color [[attribute(1)]];
    };

    vertex float4 satellite_vertex(uint vid [[vertex_id]],
                                    constant SatelliteVertexIn* vertices [[buffer(0)]],
                                    constant Uniforms &uniforms [[buffer(1)]]) {
        float4 worldPos = vertices[vid].position;
        float4 clipPos = uniforms.projectionMatrix * uniforms.viewMatrix * worldPos;
        clipPos.z = clipPos.w;
        return clipPos;
    }

    fragment float4 satellite_fragment(float4 position [[position]],
                                        float4 color [[color(0)]]) {
        return color;
    }

    // === INSTANCED SATELLITE SHADERS ===
    struct SatelliteInstanceData {
        float4 position;
        float4 color;
    };

    struct SatelliteInstancedVertexOut {
        float4 position [[position]];
        float4 color;
        float pointSize [[point_size]];
    };

    vertex SatelliteInstancedVertexOut satellite_instanced_vertex(uint iid [[instance_id]],
                                                                   constant SatelliteInstanceData* instances [[buffer(0)]],
                                                                   constant Uniforms &uniforms [[buffer(1)]]) {
        SatelliteInstancedVertexOut out;
        float4 worldPos = instances[iid].position;
        float4 clipPos = uniforms.projectionMatrix * uniforms.viewMatrix * worldPos;
        clipPos.z = clipPos.w;
        out.position = clipPos;
        out.pointSize = 3.0;
        out.color = instances[iid].color;
        return out;
    }

    fragment float4 satellite_instanced_fragment(SatelliteInstancedVertexOut in [[stage_in]]) {
        return in.color;
    }

    // === BLACK HOLE LENSING SHADERS ===
    struct BlackHoleUniforms {
        float3 position;
        float mass;
        float spinParameter;
        float accretionRate;
        float _padding0;
        float2 _padding1;
    };

    vertex float4 blackhole_lensing_vertex(uint vid [[vertex_id]],
                                            constant float4* positions [[buffer(0)]]) {
        return positions[vid];
    }

    fragment float4 blackhole_lensing_fragment(float4 position [[position]],
                                               constant BlackHoleUniforms &bh [[buffer(1)]],
                                               constant Uniforms &uniforms [[buffer(2)]]) {
        float2 uv = position.xy;
        float2 screenPos = uv;

        float4 clipPos = float4(uv, 1.0, 1.0);
        float4x4 invProj = uniforms.projectionMatrix;
        float4x4 invView = uniforms.viewMatrix;
        float3 rayDir = (invView * float4(invProj * clipPos)).xyz;

        float3 bhPos = bh.position;
        float viewDist = length(bhPos - (invView * float4(0,0,0,1)).xyz);

        float schwarzschild = 2.0 * bh.mass;
        float photonSphere = 1.5 * schwarzschild;

        float3 toBH = normalize(bhPos - rayDir * viewDist);
        float closestApproach = length(cross(rayDir, bhPos));

        float deflection = 4.0 * bh.mass / max(closestApproach * closestApproach, 0.001);
        float2 offset = deflection * normalize(bhPos.xy - screenPos);
        uv += offset * 0.01;

        float distToCenter = length(screenPos - bhPos.xy);
        float eventHorizonFade = smoothstep(schwarzschild * 0.5, schwarzschild * 2.0, distToCenter);

        float photonRingIntensity = exp(-pow((distToCenter - photonSphere) / max(schwarzschild * 0.1, 0.001), 2.0)) * 2.0;

        float3 photonColor = float3(1.0, 0.8, 0.4) * photonRingIntensity;

        return float4(photonColor * (1.0 - eventHorizonFade), 1.0 - eventHorizonFade);
    }

    struct AccretionDiskVertexOut {
        float4 position [[position]];
        float2 uv;
        float3 worldPos;
    };

    vertex AccretionDiskVertexOut accretion_disk_vertex(uint vid [[vertex_id]],
                                                         constant float4* diskVertices [[buffer(0)]],
                                                         constant Uniforms &uniforms [[buffer(1)]],
                                                         constant float4x4 &modelMatrix [[buffer(2)]]) {
        AccretionDiskVertexOut out;
        float4 localPos = diskVertices[vid];
        float4 worldPos = modelMatrix * float4(localPos.x, 0.0, localPos.z, 1.0);
        out.worldPos = worldPos.xyz;
        float4 viewPos = uniforms.viewMatrix * worldPos;
        out.position = uniforms.projectionMatrix * viewPos;
        out.uv = float2(localPos.x, localPos.z);
        return out;
    }

    fragment float4 accretion_disk_fragment(AccretionDiskVertexOut in [[stage_in]],
                                              constant BlackHoleUniforms &bh [[buffer(0)]],
                                              constant Uniforms &uniforms [[buffer(1)]]) {
        float dist = length(in.worldPos - bh.position);
        float schwarzschild = 2.0 * bh.mass;
        float isco = 3.0 * schwarzschild;
        float outerEdge = 10.0 * schwarzschild;

        float radialT = smoothstep(isco, outerEdge, dist);
        float3 hotColor = float3(0.8, 0.85, 1.0);
        float3 coolColor = float3(1.0, 0.4, 0.1);
        float3 diskColor = mix(hotColor, coolColor, radialT);

        float3 viewDir = normalize(float3(uniforms.viewMatrix[0][2], uniforms.viewMatrix[1][2], uniforms.viewMatrix[2][2]));
        float angle = atan2(in.worldPos.z - bh.position.z, in.worldPos.x - bh.position.x);
        float dopplerFactor = 1.0 + 0.3 * sin(angle);
        diskColor *= dopplerFactor;

        float redshift = 1.0 - smoothstep(isco, isco * 2.0, dist) * 0.5;
        diskColor *= redshift;

        float radialFade = smoothstep(isco * 0.9, isco, dist) * (1.0 - smoothstep(outerEdge * 0.8, outerEdge, dist));
        float alpha = radialFade * 0.8;

        diskColor *= bh.accretionRate * 2.0 + 0.5;

        return float4(diskColor * alpha, alpha);
    }

    // === COMET PARTICLE SHADERS ===
    struct CometParticleIn {
        float3 position;
        float3 velocity;
        float lifetime;
        float maxLifetime;
        int type;
        float3 _padding;
    };

    vertex float4 comet_particle_vertex(uint vid [[vertex_id]],
                                          constant CometParticleIn* particles [[buffer(0)]],
                                          constant Uniforms &uniforms [[buffer(1)]],
                                          constant float3 &cometPosition [[buffer(2)]]) {
        CometParticleIn particle = particles[vid];
        float4 worldPos = float4(particle.position, 1.0);
        float4 viewPos = uniforms.viewMatrix * worldPos;
        float4 clipPos = uniforms.projectionMatrix * viewPos;

        float dist = length(viewPos.xyz);
        float lifeRatio = particle.lifetime / max(particle.maxLifetime, 0.01);
        float size = mix(2.0, 6.0, lifeRatio) * 100.0 / max(dist, 0.1);
        clipPos.z = clipPos.w;

        return clipPos;
    }

    fragment float4 comet_particle_fragment(float4 position [[position]],
                                             float2 pointCoord [[point_coord]],
                                             constant CometParticleIn* particles [[buffer(0)]],
                                             constant Uniforms &uniforms [[buffer(1)]]) {
        return float4(1.0, 0.9, 0.7, 0.8);
    }

    // === COMET COMPUTE SHADER ===
    kernel void comet_update_particles(device CometParticleIn* particles [[buffer(0)]],
                                        constant float3 &cometPosition [[buffer(1)]],
                                        constant float3 &sunPosition [[buffer(2)]],
                                        constant float &dt [[buffer(3)]],
                                        constant uint &count [[buffer(4)]],
                                        uint gid [[thread_position_in_grid]]) {
        if (gid >= count) return;

        CometParticleIn particle = particles[gid];

        float3 sunDir = normalize(sunPosition - particle.position);
        float dist2sun = length(sunPosition - particle.position);
        float G = 6.674e-11;
        float sunMass = 1.989e30;
        float gravity = G * sunMass / max(dist2sun * dist2sun, 1.0);

        float3 gravityAccel = -normalize(particle.position) * gravity;
        float radiationPressure = particle.type == 1 ? 100.0 : 1.0;
        float3 radAccel = sunDir * radiationPressure;

        float3 accel = gravityAccel + radAccel * 0.001;
        particle.velocity += accel * dt;
        particle.position += particle.velocity * dt;
        particle.lifetime -= dt;

        if (particle.lifetime <= 0.0) {
            float theta = fract(sin(float(gid) * 12.9898 + 78.233) * 43758.5453) * 6.2832;
            float phi = fract(sin(float(gid) * 43.12 + 21.73) * 23421.631) * 3.1416;
            float spread = 0.3;
            particle.position = cometPosition + float3(spread * cos(theta) * sin(phi), spread * cos(phi), spread * sin(theta) * sin(phi));
            particle.lifetime = particle.maxLifetime;
            float3 awayFromSun = normalize(cometPosition - sunPosition);
            particle.velocity = awayFromSun * mix(0.5, 2.0, float(particle.type));
        }

        particles[gid] = particle;
    }

    // === NEBULA SHADERS ===

    struct NebulaFragmentUniforms {
        float4x4 viewMatrix;
        float4x4 projectionMatrix;
        float4x4 invProjection;
        float3 nebulaPosition;
        float nebulaSize;
        int nebulaType;
        float time;
        int pad0;
        int pad1;
    };

    float nebulaHash(float3 p) {
        float h = dot(p, float3(127.1, 311.7, 74.7));
        return fract(sin(h) * 43758.5453123);
    }

    float nebulaNoise(float3 p) {
        float3 i = floor(p);
        float3 f = fract(p);
        f = f * f * (3.0 - 2.0 * f);
        float n000 = nebulaHash(i);
        float n001 = nebulaHash(i + float3(0, 0, 1));
        float n010 = nebulaHash(i + float3(0, 1, 0));
        float n011 = nebulaHash(i + float3(0, 1, 1));
        float n100 = nebulaHash(i + float3(1, 0, 0));
        float n101 = nebulaHash(i + float3(1, 0, 1));
        float n110 = nebulaHash(i + float3(1, 1, 0));
        float n111 = nebulaHash(i + float3(1, 1, 1));
        float x1 = mix(n000, n100, f.x);
        float x2 = mix(n010, n110, f.x);
        float x3 = mix(n001, n101, f.x);
        float x4 = mix(n011, n111, f.x);
        float y1 = mix(x1, x2, f.y);
        float y2 = mix(x3, x4, f.y);
        return mix(y1, y2, f.z);
    }

    float nebulaFbm(float3 p) {
        float value = 0.0;
        float amplitude = 0.5;
        float frequency = 1.0;
        for (int i = 0; i < 4; i++) {
            value += amplitude * nebulaNoise(p * frequency);
            frequency *= 2.0;
            amplitude *= 0.5;
        }
        return value;
    }

    struct NebulaVertexOut {
        float4 position [[position]];
        float2 texCoord;
    };

    vertex NebulaVertexOut nebula_vertex(uint vid [[vertex_id]],
                                          constant NebulaFragmentUniforms &nebula [[buffer(0)]]) {
        float2 positions[6] = {
            float2(-1, -1), float2(1, -1), float2(-1, 1),
            float2(-1, 1), float2(1, -1), float2(1, 1)
        };
        float2 uvs[6] = {
            float2(0, 0), float2(1, 0), float2(0, 1),
            float2(0, 1), float2(1, 0), float2(1, 1)
        };
        NebulaVertexOut out;
        out.position = float4(positions[vid], 0.5, 1.0);
        out.texCoord = uvs[vid];
        return out;
    }

    fragment float4 nebula_fragment(NebulaVertexOut in [[stage_in]],
                                     constant NebulaFragmentUniforms &nebula [[buffer(0)]]) {
        float2 uv = in.texCoord * 2.0 - 1.0;

        float4 rayClipNear = nebula.invProjection * float4(uv, 0.0, 1.0);
        float3 rayDir = normalize(rayClipNear.xyz / rayClipNear.w);
        float4x4 invView = nebula.viewMatrix;
        float3 worldRayDir = normalize((invView * float4(rayDir, 0.0)).xyz);
        float3 camPos = float3(invView[3].x, invView[3].y, invView[3].z);

        float3 toNebula = nebula.nebulaPosition - camPos;
        float distToNebula = length(toNebula);
        float3 nebulaDir = toNebula / max(distToNebula, 0.001);

        float tCenter = dot(toNebula, worldRayDir);
        float3 closestPoint = camPos + worldRayDir * tCenter;
        float minDist = length(closestPoint - nebula.nebulaPosition);

        float boundingRadius = nebula.nebulaSize * 1.5;
        if (minDist > boundingRadius && tCenter > 0.0) {
            return float4(0, 0, 0, 0);
        }

        float3 accumColor = float3(0, 0, 0);
        float accumAlpha = 0.0;

        float3 startPt = camPos + worldRayDir * max(tCenter - boundingRadius, 0.1);
        float stepSize = boundingRadius * 2.0 / 64.0;

        for (int i = 0; i < 64 && accumAlpha < 0.95; i++) {
            float3 samplePos = startPt + worldRayDir * (float(i) * stepSize);
            float3 toCenter = samplePos - nebula.nebulaPosition;
            float distFromCenter = length(toCenter);
            float normalizedDist = distFromCenter / max(nebula.nebulaSize, 0.001);

            if (normalizedDist > 1.5) {
                startPt += worldRayDir * stepSize;
                continue;
            }

            float gaussianFalloff = exp(-normalizedDist * normalizedDist * 2.0);
            float density = nebulaFbm(samplePos / nebula.nebulaSize * 3.0 + float3(nebula.time * 0.01));
            density *= gaussianFalloff;

            if (density < 0.01) {
                startPt += worldRayDir * stepSize;
                continue;
            }

            float3 color = float3(0, 0, 0);
            float alpha = 0.0;

            if (nebula.nebulaType == 0) {
                float hAlpha = exp(-normalizedDist * normalizedDist * 4.0) * density;
                float3 haColor = float3(0.8, 0.15, 0.3) * hAlpha;
                float blueRef = nebulaFbm(samplePos / nebula.nebulaSize * 5.0 + float3(10.0));
                float3 reflColor = float3(0.2, 0.4, 0.9) * blueRef * density * 0.3;
                float starGlow = exp(-normalizedDist * normalizedDist * 8.0) * density * 2.0;
                float3 starColor = float3(0.9, 0.9, 1.0) * starGlow;
                color = haColor + reflColor + starColor;
                alpha = hAlpha * 0.5 + blueRef * density * 0.1;
            } else if (nebula.nebulaType == 1) {
                float shells = sin(normalizedDist * 20.0) * 0.5 + 0.5;
                shells *= exp(-normalizedDist * 2.0) * density;
                float core = exp(-normalizedDist * normalizedDist * 16.0) * density;
                float3 shellColor = float3(0.2, 0.6, 0.5) * shells;
                float3 coreColor = float3(0.3, 0.8, 0.7) * core;
                color = shellColor + coreColor;
                alpha = (shells + core) * 0.6;
            } else {
                float absorption = density * exp(-normalizedDist * normalizedDist * 1.5);
                color = float3(0.02, 0.005, 0.008) * absorption;
                alpha = absorption * 0.3;
            }

            alpha = max(alpha, 0.0);
            accumColor += color * (1.0 - accumAlpha) * stepSize * 0.1;
            accumAlpha += alpha * (1.0 - accumAlpha) * stepSize * 0.1;

            startPt += worldRayDir * stepSize;
        }

        accumAlpha = clamp(accumAlpha, 0.0, 1.0);
        return float4(accumColor, accumAlpha);
    }

    // === GALAXY SHADERS ===

    typedef struct {
        float3 position;
        float3 velocity;
        float4 color;
        float size;
        int particleType;
        int pad0;
        int pad1;
        int pad2;
    } GalaxyParticleData;

    struct GalaxyVertexOut {
        float4 position [[position]];
        float pointSize [[point_size]];
        float4 color;
        int particleType;
    };

    vertex GalaxyVertexOut galaxy_vertex(uint vid [[vertex_id]],
                                           constant GalaxyParticleData* particles [[buffer(0)]],
                                           constant Uniforms &uniforms [[buffer(1)]]) {
        GalaxyVertexOut out;
        GalaxyParticleData p = particles[vid];
        float4 worldPos = float4(p.position * 100.0, 1.0);
        float4 viewPos = uniforms.viewMatrix * worldPos;
        float4 clipPos = uniforms.projectionMatrix * viewPos;
        out.position = clipPos;
        float distance = length(viewPos.xyz);
        float apparentSize = p.size * 500.0 / max(distance, 0.1);
        out.pointSize = clamp(apparentSize, 1.0, 12.0);
        out.color = p.color;
        out.particleType = p.particleType;
        return out;
    }

    fragment float4 galaxy_fragment(GalaxyVertexOut in [[stage_in]],
                                     float2 pointCoord [[point_coord]]) {
        float2 coord = pointCoord * 2.0 - 1.0;
        float dist = length(coord);
        if (dist > 1.0) {
            discard_fragment();
        }
        float intensity = exp(-dist * dist * 3.0);

        if (in.particleType == 2) {
            float3 dustColor = float3(0.4, 0.15, 0.05);
            return float4(dustColor * intensity * 0.3, intensity * in.color.a * 0.3);
        }

        return float4(in.color.rgb * intensity, intensity * in.color.a * 0.8);
    }

    // === GALAXY BILLBOARD SHADERS ===

    typedef struct {
        float3 position;
        float size;
        float3 color;
        float rotation;
        float pad0;
        float pad1;
    } DistantGalaxyData;

    struct GalaxyBillboardVertexOut {
        float4 position [[position]];
        float pointSize [[point_size]];
        float4 color;
        float rotation;
    };

    vertex GalaxyBillboardVertexOut galaxy_billboard_vertex(uint vid [[vertex_id]],
                                                              constant DistantGalaxyData* galaxies [[buffer(0)]],
                                                              constant Uniforms &uniforms [[buffer(1)]]) {
        GalaxyBillboardVertexOut out;
        DistantGalaxyData galaxy = galaxies[vid];
        float4 worldPos = float4(galaxy.position, 1.0);
        float4 viewPos = uniforms.viewMatrix * worldPos;
        float4 clipPos = uniforms.projectionMatrix * viewPos;
        out.position = clipPos;
        float distance = length(viewPos.xyz);
        out.pointSize = clamp(galaxy.size * 500.0 / max(distance, 0.1), 3.0, 64.0);
        out.color = float4(galaxy.color, 1.0);
        out.rotation = galaxy.rotation;
        return out;
    }

    fragment float4 galaxy_billboard_fragment(GalaxyBillboardVertexOut in [[stage_in]],
                                                float2 pointCoord [[point_coord]]) {
        float2 coord = pointCoord * 2.0 - 1.0;
        float cosR = cos(in.rotation);
        float sinR = sin(in.rotation);
        float2 rotated = float2(
            coord.x * cosR - coord.y * sinR,
            coord.x * sinR + coord.y * cosR
        );
        float2 elliptical = float2(rotated.x * 0.5, rotated.y);
        float dist = length(elliptical);
        if (dist > 1.2) {
            discard_fragment();
        }
        float glowIntensity = exp(-dist * dist * 2.0);
        float coreIntensity = exp(-dist * dist * 8.0) * 0.5;
        float totalIntensity = glowIntensity + coreIntensity;
        return float4(in.color.rgb * totalIntensity, totalIntensity * 0.85);
    }

    // === OVERLAY SHADERS ===

    struct OverlayVertexIn {
        float2 position;
        float4 color;
    };

    struct OverlayVertexOut {
        float4 position [[position]];
        float4 color;
    };

    vertex OverlayVertexOut overlay_vertex(uint vid [[vertex_id]],
                                            constant OverlayVertexIn* vertices [[buffer(0)]],
                                            constant float2& viewSize [[buffer(1)]]) {
        OverlayVertexIn v = vertices[vid];
        OverlayVertexOut out;
        float2 ndc;
        ndc.x = (v.position.x / viewSize.x) * 2.0 - 1.0;
        ndc.y = 1.0 - (v.position.y / viewSize.y) * 2.0;
        out.position = float4(ndc, 0.0, 1.0);
        out.color = v.color;
        return out;
    }

    fragment float4 overlay_fragment(OverlayVertexOut in [[stage_in]]) {
        return in.color;
    }

    // === LABEL SHADERS ===

    typedef struct {
        float3 position;
        float size;
        float4 color;
        float alpha;
        float aspectRatio;
        float2 pad;
    } LabelData;

    struct LabelVertexOut {
        float4 position [[position]];
        float pointSize [[point_size]];
        float4 color;
        float alpha;
        float aspectRatio;
    };

    vertex LabelVertexOut label_vertex(constant LabelData& label [[buffer(0)]],
                                        constant Uniforms &uniforms [[buffer(1)]]) {
        LabelVertexOut out;
        float4 worldPos = float4(label.position, 1.0);
        float4 viewPos = uniforms.viewMatrix * worldPos;
        float4 clipPos = uniforms.projectionMatrix * viewPos;
        out.position = clipPos;
        float distance = length(viewPos.xyz);
        float perspectiveSize = label.size * 500.0 / max(distance, 0.1);
        out.pointSize = clamp(perspectiveSize, 8.0, 256.0);
        out.color = label.color;
        out.alpha = label.alpha;
        out.aspectRatio = label.aspectRatio;
        return out;
    }

    fragment float4 label_fragment(LabelVertexOut in [[stage_in]],
                                    float2 pointCoord [[point_coord]],
                                    texture2d<float, access::sample> labelTexture [[texture(0)]]) {
        float2 uv = pointCoord;
        float ar = in.aspectRatio;
        if (ar > 1.0) {
            uv.y = (uv.y - 0.5) * ar + 0.5;
        } else {
            uv.x = (uv.x - 0.5) / ar + 0.5;
        }
        if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
            discard_fragment();
        }
        constexpr sampler s(filter::linear, address::clamp_to_edge);
        float4 texColor = labelTexture.sample(s, uv);
        float alpha = texColor.a * in.alpha;
        return float4(in.color.rgb * texColor.rgb * alpha, alpha);
    }

    // === CONSTELLATION LINE SHADERS ===

    struct ConstellationVertexIn {
        float4 position [[attribute(0)]];
        float4 color [[attribute(1)]];
    };

    struct ConstellationLineVertexOut {
        float4 position [[position]];
        float4 color;
    };

    vertex ConstellationLineVertexOut constellation_line_vertex(ConstellationVertexIn in [[stage_in]],
                                                                  constant Uniforms &uniforms [[buffer(1)]]) {
        ConstellationLineVertexOut out;
        float4 worldPos = uniforms.modelMatrix * in.position;
        float4 viewPos = uniforms.viewMatrix * worldPos;
        out.position = uniforms.projectionMatrix * viewPos;
        out.color = in.color;
        return out;
    }

    fragment float4 constellation_line_fragment(ConstellationLineVertexOut in [[stage_in]]) {
        return float4(in.color.rgb, in.color.a);
    }

    // === DEEP SKY OBJECT SHADERS ===

    typedef struct {
        float3 position;
        float size;
        float4 color;
        int typeCode;
        float magnitude;
    } DeepSkySpriteData;

    struct DeepSkyVertexOut {
        float4 position [[position]];
        float pointSize [[point_size]];
        float4 color;
        int typeCode;
        float magnitude;
    };

    vertex DeepSkyVertexOut deep_sky_vertex(uint vid [[vertex_id]],
                                              constant DeepSkySpriteData* sprites [[buffer(0)]],
                                              constant Uniforms &uniforms [[buffer(1)]]) {
        DeepSkyVertexOut out;
        DeepSkySpriteData sprite = sprites[vid];
        float4 worldPos = float4(sprite.position, 1.0);
        float4 viewPos = uniforms.viewMatrix * worldPos;
        float4 clipPos = uniforms.projectionMatrix * viewPos;
        out.position = clipPos;
        float distance = length(viewPos.xyz);
        float apparentSize = sprite.size * 300.0 / max(distance, 0.1);
        out.pointSize = clamp(apparentSize, 2.0, 40.0);
        out.color = sprite.color;
        out.typeCode = sprite.typeCode;
        out.magnitude = sprite.magnitude;
        return out;
    }

    fragment float4 deep_sky_fragment(DeepSkyVertexOut in [[stage_in]],
                                        float2 pointCoord [[point_coord]]) {
        float2 coord = pointCoord * 2.0 - 1.0;
        float dist = length(coord);

        if (in.typeCode == 0) {
            float glow = exp(-dist * dist * 2.0);
            float core = exp(-dist * dist * 10.0) * 0.4;
            float ellipticalFade = 1.0 - smoothstep(0.6, 1.2, dist);
            float intensity = (glow + core) * ellipticalFade;
            return float4(in.color.rgb * intensity, intensity * in.color.a);
        } else if (in.typeCode == 1) {
            float noise = fract(sin(dot(coord * 3.0, float2(12.9898, 78.233))) * 43758.5453);
            float glow = exp(-dist * dist * 1.5);
            float irregular = glow * (0.7 + 0.3 * noise);
            float core = exp(-dist * dist * 6.0) * 0.3;
            float intensity = irregular + core;
            return float4(in.color.rgb * intensity, intensity * in.color.a * 0.7);
        } else if (in.typeCode == 2) {
            if (dist > 1.0) discard_fragment();
            float disc = smoothstep(1.0, 0.3, dist);
            float dots = step(0.5, fract(length(coord * 8.0)));
            float intensity = disc * (0.6 + 0.4 * dots);
            return float4(in.color.rgb * intensity, intensity * in.color.a * 0.8);
        } else if (in.typeCode == 3) {
            float ring = abs(dist - 0.5);
            float ringGlow = exp(-ring * ring * 20.0);
            float core = exp(-dist * dist * 8.0) * 0.2;
            float intensity = ringGlow + core;
            return float4(in.color.rgb * intensity, intensity * in.color.a * 0.8);
        }

        float intensity = exp(-dist * dist * 3.0);
        return float4(in.color.rgb * intensity, intensity * in.color.a * 0.6);
    }
    """
}

@MainActor
class Renderer: NSObject, MTKViewDelegate {
    let device: MTLDevice
    let commandQueue: MTLCommandQueue
    var starPipeline: MTLRenderPipelineState?
    var planetPipeline: MTLRenderPipelineState?
    var sunPipeline: MTLRenderPipelineState?
    var satellitePipeline: MTLRenderPipelineState?
    var blackholePipeline: MTLRenderPipelineState?
    var cometPipeline: MTLRenderPipelineState?
    let depthStencilState: MTLDepthStencilState
    var camera: Camera
    var uniforms: Uniforms
    var lastFrameTime: TimeInterval
    var startTime: TimeInterval
    var starRenderer: StarRenderer
    var spatialEngine: SpatialEngine?
    var skyboxRenderer: SkyboxRenderer
    var celestialBodyRenderer: CelestialBodyRenderer
    var atmosphereRenderer: AtmosphereRenderer
    var sunRenderer: SunRenderer
    var textureManager: TextureManager
    var postProcessRenderer: PostProcessRenderer
    var ringRenderer: RingRenderer
    var orbitRenderer: OrbitRenderer
    var satelliteRenderer: SatelliteRenderer
    var blackHoleRenderer: BlackHoleRenderer
    var cometRenderer: CometRenderer
    var nebulaRenderer: NebulaRenderer
    var galaxyRenderer: GalaxyRenderer
    var overlayRenderer: OverlayRenderer
    var labelRenderer: LabelRenderer
    var constellationRenderer: ConstellationRenderer
    var deepSkyRenderer: DeepSkyRenderer
    var inputHandler: InputHandler
    var scenePicker: ScenePicker
    var planetPositions: [String: SIMD3<Double>] = [:]
    var metalView: MTKView?

    init(metalView: MTKView) {
        self.metalView = metalView
        guard let device = MTLCreateSystemDefaultDevice(),
              let commandQueue = device.makeCommandQueue() else {
            fatalError("Metal is not supported on this device")
        }
        self.device = device
        self.commandQueue = commandQueue

        metalView.device = device

        let shaderLib = ShaderLibrary(device: device)

        let depthDescriptor = MTLDepthStencilDescriptor()
        depthDescriptor.depthCompareFunction = .less
        depthDescriptor.isDepthWriteEnabled = true
        depthStencilState = device.makeDepthStencilState(descriptor: depthDescriptor)!

        let hdrFormat = MTLPixelFormat.rgba16Float

        func makePipeline(
            vertexName: String,
            fragmentName: String,
            pixelFormat: MTLPixelFormat = hdrFormat,
            isFullscreenQuad: Bool = false
        ) -> MTLRenderPipelineState? {
            let descriptor = MTLRenderPipelineDescriptor()
            descriptor.vertexFunction = shaderLib.makeFunction(name: vertexName)
            descriptor.fragmentFunction = shaderLib.makeFunction(name: fragmentName)
            guard let _ = descriptor.vertexFunction,
                  let _ = descriptor.fragmentFunction else {
                print("⚠️ Shader functions not found for \(vertexName) — pass disabled")
                return nil
            }
            descriptor.colorAttachments[0].pixelFormat = pixelFormat
            if !isFullscreenQuad {
                descriptor.depthAttachmentPixelFormat = .depth32Float
            }
            do {
                return try device.makeRenderPipelineState(descriptor: descriptor)
            } catch {
                print("⚠️ Pipeline init failed for \(vertexName): \(error) — pass disabled")
                return nil
            }
        }

        starPipeline = makePipeline(vertexName: "star_vertex", fragmentName: "star_fragment")
        planetPipeline = makePipeline(vertexName: "planet_vertex", fragmentName: "planet_fragment")
        sunPipeline = makePipeline(vertexName: "sun_vertex", fragmentName: "sun_fragment")
        satellitePipeline = makePipeline(vertexName: "satellite_vertex", fragmentName: "satellite_fragment")
        blackholePipeline = makePipeline(vertexName: "blackhole_vertex", fragmentName: "blackhole_fragment")
        cometPipeline = makePipeline(vertexName: "comet_vertex", fragmentName: "comet_fragment")

        postProcessRenderer = PostProcessRenderer(device: device, library: shaderLib.library)

        starRenderer = StarRenderer(device: device, library: shaderLib.library, colorPixelFormat: hdrFormat)
        starRenderer.generateStars(count: 5000, device: device)
        spatialEngine = SpatialEngine()
        starRenderer.spatialEngine = spatialEngine

        skyboxRenderer = SkyboxRenderer(device: device, library: shaderLib.library, colorPixelFormat: hdrFormat)

        celestialBodyRenderer = CelestialBodyRenderer(device: device, library: shaderLib.library, colorPixelFormat: hdrFormat)
        atmosphereRenderer = AtmosphereRenderer(device: device, library: shaderLib.library, colorPixelFormat: hdrFormat)
        sunRenderer = SunRenderer(device: device, library: shaderLib.library, colorPixelFormat: hdrFormat)
        sunRenderer.startSDOListener(liveData: AppCoordinator.shared.liveData)
        textureManager = TextureManager(device: device)
        ringRenderer = RingRenderer(device: device, library: shaderLib.library, colorPixelFormat: hdrFormat)
        orbitRenderer = OrbitRenderer(device: device, library: shaderLib.library, colorPixelFormat: hdrFormat)
        satelliteRenderer = SatelliteRenderer(device: device, library: shaderLib.library, colorPixelFormat: hdrFormat)
        blackHoleRenderer = BlackHoleRenderer(device: device, library: shaderLib.library, colorPixelFormat: hdrFormat)
        cometRenderer = CometRenderer(device: device, library: shaderLib.library, colorPixelFormat: hdrFormat)
        nebulaRenderer = NebulaRenderer(device: device, library: shaderLib.library, colorPixelFormat: hdrFormat)
        galaxyRenderer = GalaxyRenderer(device: device, library: shaderLib.library, colorPixelFormat: hdrFormat)
        overlayRenderer = OverlayRenderer(device: device, library: shaderLib.library, colorPixelFormat: .bgra8Unorm_srgb)
        labelRenderer = LabelRenderer(device: device, library: shaderLib.library, colorPixelFormat: hdrFormat)
        constellationRenderer = ConstellationRenderer(device: device, library: shaderLib.library, colorPixelFormat: hdrFormat)
        deepSkyRenderer = DeepSkyRenderer(device: device, library: shaderLib.library, colorPixelFormat: hdrFormat)

        inputHandler = InputHandler()
        scenePicker = ScenePicker()
        camera = Camera(position: SIMD3<Double>(0, 5, 10), fov: .pi / 3, nearPlane: 0.1, farPlane: 1e15, aspect: 16.0 / 9.0, exposure: 1.0)

        uniforms = Uniforms(
            modelMatrix: matrix_identity_float4x4,
            viewMatrix: matrix_identity_float4x4,
            projectionMatrix: matrix_identity_float4x4,
            normalMatrix: matrix_identity_float4x4,
            time: 0,
            exposure: 1.0,
            bloomIntensity: 0.5,
            starTwinkleSpeed: 2.0,
            cameraPosition: SIMD3<Float>(0, 5, 10)
        )

        lastFrameTime = 0
        startTime = CACurrentMediaTime()

        super.init()

        camera.lookAt(target: .zero)
        inputHandler.cameraToFlyTo = { [weak self] name, pos in
            self?.camera.flyTo(target: pos, duration: 1.5)
            self?.inputHandler.selectedObjectName = name
            self?.inputHandler.selectedObjectPosition = pos
        }
    }

    nonisolated func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {
        Task { @MainActor in
            camera.aspect = Float(size.width / size.height)
            postProcessRenderer.ensureRenderTargets(size: size, device: device)
        }
    }

    func draw(in view: MTKView) {
        guard let drawable = view.currentDrawable else { return }

        let size = view.drawableSize
        postProcessRenderer.ensureRenderTargets(size: size, device: device)

        guard let hdrTarget = postProcessRenderer.hdrRenderTarget,
              let depthTarget = postProcessRenderer.depthTexture else {
            return
        }

        let currentDate = TimeController.shared.currentDate
        let currentTime = CACurrentMediaTime()
        if lastFrameTime == 0 {
            lastFrameTime = currentTime
        }
        let dt = currentTime - lastFrameTime
        lastFrameTime = currentTime

        inputHandler.update(camera: camera, deltaTime: dt)
        TimeController.shared.isPaused = inputHandler.timePaused
        _ = camera.updateFly(dt: dt)
        updateUniforms(dt: dt)

        satelliteRenderer.updatePositions(at: currentDate)

        guard let commandBuffer = commandQueue.makeCommandBuffer() else { return }

        let hdrRenderPass = MTLRenderPassDescriptor()
        hdrRenderPass.colorAttachments[0].texture = hdrTarget
        hdrRenderPass.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 1)
        hdrRenderPass.colorAttachments[0].loadAction = .clear
        hdrRenderPass.colorAttachments[0].storeAction = .store
        hdrRenderPass.depthAttachment.texture = depthTarget
        hdrRenderPass.depthAttachment.clearDepth = 1.0
        hdrRenderPass.depthAttachment.loadAction = .clear
        hdrRenderPass.depthAttachment.storeAction = .store

        guard let hdrEncoder = commandBuffer.makeRenderCommandEncoder(descriptor: hdrRenderPass) else {
            return
        }

        hdrEncoder.setDepthStencilState(depthStencilState)

        renderSkybox(into: hdrEncoder)
        renderStars(into: hdrEncoder)
        renderGalaxy(into: hdrEncoder)
        renderDeepSky(into: hdrEncoder)
        renderNebulae(into: hdrEncoder)

        let showConstellations = AppSettings.shared.constellationLines || AppState.shared.showConstellations
        if showConstellations {
            renderConstellations(into: hdrEncoder)
        }

        if AppState.shared.showOrbitLines {
            renderOrbits(into: hdrEncoder)
        }

        renderCelestialBodies(into: hdrEncoder)
        renderBlackHoles(into: hdrEncoder)
        renderComets(into: hdrEncoder)
        renderSun(into: hdrEncoder)
        renderSatellites(into: hdrEncoder)
        renderEffects(into: hdrEncoder)

        if AppSettings.shared.starLabelMode != .none || AppSettings.shared.planetLabels {
            renderLabels(into: hdrEncoder)
        }

        hdrEncoder.endEncoding()

        guard let bloomResult = postProcessRenderer.renderBloom(
            commandBuffer: commandBuffer,
            sourceTexture: hdrTarget,
            uniforms: uniforms
        ) else {
            commandBuffer.present(drawable)
            commandBuffer.commit()
            return
        }

        postProcessRenderer.tonemap(
            commandBuffer: commandBuffer,
            sourceTexture: bloomResult,
            drawableTexture: drawable.texture,
            uniforms: uniforms
        )

        let overlayPass = MTLRenderPassDescriptor()
        overlayPass.colorAttachments[0].texture = drawable.texture
        overlayPass.colorAttachments[0].loadAction = .load
        overlayPass.colorAttachments[0].storeAction = .store
        if let overlayEncoder = commandBuffer.makeRenderCommandEncoder(descriptor: overlayPass) {
            overlayRenderer.render(encoder: overlayEncoder, camera: camera, viewSize: view.drawableSize, uniforms: uniforms)
            overlayEncoder.endEncoding()
        }

        commandBuffer.present(drawable)
        commandBuffer.commit()
    }

    func updateUniforms(dt: TimeInterval = 0) {
        let elapsed = CACurrentMediaTime() - startTime
        uniforms = Uniforms(
            modelMatrix: matrix_identity_float4x4,
            viewMatrix: camera.viewMatrix,
            projectionMatrix: camera.projectionMatrix,
            normalMatrix: matrix_identity_float4x4,
            time: Float(elapsed),
            exposure: camera.exposure,
            bloomIntensity: 0.5,
            starTwinkleSpeed: 2.0,
            cameraPosition: SIMD3<Float>(camera.position)
        )
    }

    func renderSkybox(into encoder: MTLRenderCommandEncoder) {
        skyboxRenderer.render(encoder: encoder, uniforms: uniforms)
    }

    func renderStars(into encoder: MTLRenderCommandEncoder) {
        starRenderer.render(encoder: encoder, uniforms: uniforms, cameraPosition: camera.position)
    }

    func renderCelestialBodies(into encoder: MTLRenderCommandEncoder) {
        let AU_IN_METERS: Double = 1.496e11
        let AU_TO_SCENE: Double = 200.0
        let meterToScene: Double = AU_TO_SCENE / AU_IN_METERS

        let sunInfo = SolarSystemCatalog.shared.catalog["sun"]
        let sunRadiusScene = Float((sunInfo?.radius ?? 6.9634e8) * meterToScene)
        let sunBody = CelestialBodyDataSwift(
            position: SIMD3<Float>(0, 0, 0),
            mass: Float(sunInfo?.mass ?? 1.989e30),
            radius: sunRadiusScene,
            bodyType: 0,
            surfaceColor: SIMD4<Float>(1.0, 0.9, 0.7, 1.0)
        )
        celestialBodyRenderer.render(
            encoder: encoder,
            body: sunBody,
            texture: textureManager.getTexture(named: sunInfo?.textureName ?? "sun_texture"),
            uniforms: uniforms
        )

        for (name, position) in planetPositions {
            guard let info = SolarSystemCatalog.shared.catalog[name] else { continue }
            let radiusScene = Float(info.radius * meterToScene)
            let body = CelestialBodyDataSwift(
                position: SIMD3<Float>(
                    Float(position.x * meterToScene),
                    Float(position.y * meterToScene),
                    Float(position.z * meterToScene)
                ),
                mass: Float(info.mass),
                radius: radiusScene,
                bodyType: 1,
                surfaceColor: SIMD4<Float>(0.5, 0.5, 0.5, 1.0)
            )
            celestialBodyRenderer.render(
                encoder: encoder,
                body: body,
                texture: textureManager.getTexture(named: info.textureName ?? "earth_texture_8k"),
                uniforms: uniforms
            )

            if name == "earth" {
                atmosphereRenderer.render(
                    encoder: encoder,
                    position: body.position,
                    radius: body.radius,
                    params: .earth,
                    uniforms: uniforms
                )
            }
            
            if name == "venus" {
                atmosphereRenderer.render(
                    encoder: encoder,
                    position: body.position,
                    radius: body.radius,
                    params: .venus,
                    uniforms: uniforms
                )
            }
            
            if name == "mars" {
                atmosphereRenderer.render(
                    encoder: encoder,
                    position: body.position,
                    radius: body.radius,
                    params: .mars,
                    uniforms: uniforms
                )
            }
            
            if name == "saturn" {
                let innerRadius = body.radius * 1.2
                let outerRadius = body.radius * 2.3
                ringRenderer.render(
                    encoder: encoder,
                    innerRadius: innerRadius,
                    outerRadius: outerRadius,
                    position: body.position,
                    sunPosition: SIMD3<Float>(0, 0, 0),
                    planetPosition: body.position,
                    planetRadius: body.radius,
                    uniforms: uniforms
                )
            }
        }
    }

    func renderSun(into encoder: MTLRenderCommandEncoder) {
        sunRenderer.updateParticles(dt: lastFrameTime > 0 ? 1.0/60.0 : 0)
        sunRenderer.render(encoder: encoder, uniforms: uniforms)
    }

    func renderSatellites(into encoder: MTLRenderCommandEncoder) {
        satelliteRenderer.render(encoder: encoder, uniforms: uniforms)
    }
    
    func renderBlackHoles(into encoder: MTLRenderCommandEncoder) {
        for blackHole in bridgeData.injectedBlackHoles {
            let bhUniforms = BlackHoleUniformsSwift(
                position: SIMD3<Float>(blackHole.position),
                mass: Float(blackHole.mass),
                spinParameter: Float(blackHole.spin),
                accretionRate: blackHole.showAccretionDisk ? 1.0 : 0.0
            )
            blackHoleRenderer.render(encoder: encoder, blackHole: bhUniforms, uniforms: uniforms)
        }
    }
    
    func renderComets(into encoder: MTLRenderCommandEncoder) {
        let julianDate = bridgeData.currentJulianDate
        
        for comet in bridgeData.injectedComets {
            let position = bridgeData.orbitRendererRef.position(elements: comet.elements, at: julianDate)
            let posFloat = SIMD3<Float>(Float(position.x), Float(position.y), Float(position.z))
            cometRenderer.render(encoder: encoder, cometPosition: posFloat, uniforms: uniforms)
        }
    }
    
    func renderOrbits(into encoder: MTLRenderCommandEncoder) {
        let allPlanets = KeplerianOrbit.allPlanets
        let planetColors: [SIMD4<Float>] = [
            SIMD4<Float>(0.7, 0.7, 0.7, 0.3),
            SIMD4<Float>(0.9, 0.8, 0.5, 0.3),
            SIMD4<Float>(0.3, 0.5, 1.0, 0.4),
            SIMD4<Float>(1.0, 0.4, 0.2, 0.3),
            SIMD4<Float>(0.9, 0.7, 0.4, 0.3),
            SIMD4<Float>(0.9, 0.8, 0.5, 0.3),
            SIMD4<Float>(0.5, 0.8, 0.9, 0.3),
            SIMD4<Float>(0.3, 0.4, 1.0, 0.3),
            SIMD4<Float>(0.6, 0.6, 0.6, 0.2)
        ]

        let auToScene: Float = 200.0

        for (index, elements) in allPlanets.enumerated() {
            let orbitPoints = orbitRenderer.computeOrbitPoints(
                semiMajorAxis: Float(elements.semiMajorAxis) * auToScene,
                eccentricity: Float(elements.eccentricity),
                inclination: Float(elements.inclination),
                longitudeOfAscendingNode: Float(elements.longitudeOfAscendingNode),
                argumentOfPeriapsis: Float(elements.argumentOfPeriapsis),
                meanAnomaly: 0,
                segments: 360
            )
            let color = index < planetColors.count ? planetColors[index] : SIMD4<Float>(0.5, 0.5, 0.5, 0.3)
            orbitRenderer.renderOrbitLine(encoder: encoder, positions: orbitPoints, color: color, uniforms: uniforms)
        }
    }

func renderEffects(into encoder: MTLRenderCommandEncoder) {
    }

    func renderLabels(into encoder: MTLRenderCommandEncoder) {
        labelRenderer.render(encoder: encoder, camera: camera, uniforms: uniforms, viewSize: CGSize(width: CGFloat(camera.aspect * 1000), height: 1000))
    }

    func renderConstellations(into encoder: MTLRenderCommandEncoder) {
        constellationRenderer.render(encoder: encoder, uniforms: uniforms, enabled: AppSettings.shared.constellationLines)
    }

    func renderDeepSky(into encoder: MTLRenderCommandEncoder) {
        deepSkyRenderer.render(encoder: encoder, uniforms: uniforms)
    }

    func renderNebulae(into encoder: MTLRenderCommandEncoder) {
        nebulaRenderer.render(encoder: encoder, position: SIMD3<Float>(50, 10, -30), size: 15.0, nebulaType: .emission, uniforms: uniforms)
    }

    func renderGalaxy(into encoder: MTLRenderCommandEncoder) {
        galaxyRenderer.render(encoder: encoder, uniforms: uniforms)
    }

    func buildSceneGraph() -> SceneGraph {
        let graph = SceneGraph()
        
        let sunNode = SceneNode(name: "Sun", position: SIMD3<Double>(0, 0, 0))
        sunNode.celestialBody = CelestialBodyDataSwift(position: SIMD3<Float>(0, 0, 0), mass: 1.989e30, radius: 6.371e6, bodyType: 0, surfaceColor: SIMD4<Float>(1, 1, 1, 1))
        graph.root.addChild(sunNode)
        
        let AU_IN_METERS: Double = 1.496e11
        let AU_TO_SCENE: Double = 200.0
        let meterToScene: Double = AU_TO_SCENE / AU_IN_METERS
        
        for (name, position) in planetPositions {
            guard let info = SolarSystemCatalog.shared.catalog[name] else { continue }
            let node = SceneNode(name: name, position: position)
            let radiusScene = Float(info.radius * meterToScene)
            node.celestialBody = CelestialBodyDataSwift(
                position: SIMD3<Float>(Float(position.x * meterToScene), Float(position.y * meterToScene), Float(position.z * meterToScene)),
                mass: Float(info.mass),
                radius: radiusScene,
                bodyType: 1,
                surfaceColor: SIMD4<Float>(0.5, 0.5, 0.5, 1)
            )
            graph.root.addChild(node)
        }
        
        return graph
    }
    
    func handleEvent(_ event: NSEvent) {
        switch event.type {
        case .keyDown:
            inputHandler.handleKeyDown(event)
        case .keyUp:
            inputHandler.handleKeyUp(event)
        case .leftMouseDown:
            guard let metalView = metalView else { break }
            let eventLocation = event.locationInWindow
            let viewLocation = metalView.convert(eventLocation, from: nil)
            let screenPoint = CGPoint(x: viewLocation.x, y: metalView.drawableSize.height - viewLocation.y)
            if let pickResult = scenePicker.pick(screenPoint: screenPoint, viewSize: metalView.drawableSize, camera: camera, sceneGraph: buildSceneGraph()) {
                inputHandler.selectedObjectName = pickResult.node.name
                inputHandler.selectedObjectPosition = pickResult.worldPosition
                AppState.shared.selectObject(
                    id: pickResult.node.id,
                    name: pickResult.node.name,
                    type: "planet",
                    stats: [:],
                    description: pickResult.node.name
                )
            }
        case .leftMouseDragged, .otherMouseDragged:
            inputHandler.handleMouseDragged(event)
        case .scrollWheel:
            inputHandler.handleScrollWheel(event)
        case .rightMouseDown:
            guard let metalView = metalView else { break }
            let eventLocation = inputHandler.handleRightClick(event)
            let viewLocation = metalView.convert(eventLocation, from: nil)
            let cgPoint = CGPoint(x: viewLocation.x, y: viewLocation.y)
            AppState.shared.radialMenuPosition = cgPoint
            AppState.shared.showRadialMenu = true
        default:
            break
        }
    }
}