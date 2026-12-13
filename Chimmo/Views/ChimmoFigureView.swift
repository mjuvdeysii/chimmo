import SwiftUI

/// 七只富有生命感的德化白青瓷与窑变釉陶咩哞音符小偶（Mosto Works 窑釉微型乐器工艺）：
/// 各自拥有独立的呼吸节拍、不规则眨眼、眼神跟随（全员转眼看向正在发声的伙伴）、柔焦接地影，以及唱响时的喜悦笑眼与径向共鸣光晕。
public struct ChimmoFigureView: View {
    public let member: ChimmoMember
    public let isNight: Bool
    public let isMinor: Bool
    public let isSinging: Bool
    public let focusedDegree: Int?
    public let time: Double
    public let listeningTilt: Double

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(
        member: ChimmoMember,
        isNight: Bool,
        isMinor: Bool,
        isSinging: Bool,
        focusedDegree: Int? = nil,
        time: Double = 0,
        listeningTilt: Double = 0
    ) {
        self.member = member
        self.isNight = isNight
        self.isMinor = isMinor
        self.isSinging = isSinging
        self.focusedDegree = focusedDegree
        self.time = time
        self.listeningTilt = listeningTilt
    }

    // MARK: - Living Motion Kinematics (100% Preserved & Reduce-Motion Safe)

    // 每只小偶独有的呼吸周期（2.5s–3.7s）
    private var breathPhase: Double {
        if reduceMotion { return 0 }
        let period = 2.6 + Double(member.degree) * 0.16
        return sin((time * 2.0 * .pi / period) + Double(member.degree) * 1.1)
    }

    // 自然错峰眨眼（每 4.2–6.8 秒快速眨眼 130ms）
    private var isBlinking: Bool {
        if reduceMotion || isSinging { return false }
        let cycle = 4.3 + Double((member.degree * 7) % 5) * 0.55
        let local = (time + Double(member.degree) * 1.37).truncatingRemainder(dividingBy: cycle)
        return local >= 0 && local < 0.13
    }

    // 眼神跟随：当某只伙伴发声时，其余伙伴的瞳孔温柔看向它并略微仰望上方飘起的音珠
    private var gazeOffset: CGSize {
        if reduceMotion { return .zero }
        if isSinging {
            return CGSize(width: 0, height: -1.1)
        }
        if let target = focusedDegree {
            let delta = Double(target - member.degree)
            let gx = max(-1.5, min(1.5, delta * 0.55))
            return CGSize(width: gx, height: -0.7)
        }
        // 平时极慢的轻微眼神游移
        let wander = sin(time * 0.45 + Double(member.degree) * 2.1) * 0.7
        return CGSize(width: wander, height: 0)
    }

    private var baseTiltDegrees: Double {
        if reduceMotion { return 0 }
        let idleSway = breathPhase * 1.6
        switch member {
        case .tinki: return (isSinging ? -14.0 : -8.5) + idleSway
        case .doko: return 4.0 + idleSway
        case .udo: return -4.5 + idleSway
        case .plokko: return listeningTilt * 9.0 + idleSway * 1.5
        default: return idleSway * 0.8
        }
    }

    private var bounceOffsetY: CGFloat {
        if reduceMotion { return 0 }
        let breathY = CGFloat(breathPhase) * -1.4
        if isSinging { return -7.5 }
        if member == .plokko && isMinor { return 2.2 + breathY }
        return breathY
    }

    private var breathScale: CGSize {
        if reduceMotion { return CGSize(width: 1, height: 1) }
        if isSinging { return CGSize(width: 1.07, height: 1.09) }
        let s = CGFloat(breathPhase) * 0.018
        return CGSize(width: 1.0 - s * 0.6, height: 1.0 + s)
    }

    // MARK: - Physical Kiln-Glaze 3D Palette Derivation

    private struct CeramicRGB {
        let r: Double
        let g: Double
        let b: Double

        init(hex: UInt32) {
            self.r = Double((hex >> 16) & 0xFF) / 255.0
            self.g = Double((hex >> 8) & 0xFF) / 255.0
            self.b = Double(hex & 0xFF) / 255.0
        }

        init(r: Double, g: Double, b: Double) {
            self.r = max(0, min(1, r))
            self.g = max(0, min(1, g))
            self.b = max(0, min(1, b))
        }

        func mixed(with other: CeramicRGB, amount: Double) -> CeramicRGB {
            let t = max(0, min(1, amount))
            return CeramicRGB(
                r: r + (other.r - r) * t,
                g: g + (other.g - g) * t,
                b: b + (other.b - b) * t
            )
        }

        func color(opacity: Double = 1.0) -> Color {
            Color(.sRGB, red: r, green: g, blue: b, opacity: opacity)
        }
    }

    private var glazePalette: (highlight: Color, mid: Color, shadow: Color, rimBounce: Color, glow: Color) {
        let base = CeramicRGB(hex: member.bodyHex)
        let accent = CeramicRGB(hex: member.accentHex)
        let nightGlow = CeramicRGB(hex: member.nightGlowHex)
        let porcelainLight = CeramicRGB(hex: 0xFFFDF8)
        let kilnCoolDeep = CeramicRGB(hex: 0x101E29)

        let hi = isNight
            ? base.mixed(with: nightGlow, amount: 0.45).mixed(with: porcelainLight, amount: 0.36)
            : base.mixed(with: porcelainLight, amount: 0.56)
        let mid = isNight
            ? base.mixed(with: nightGlow, amount: 0.14)
            : base
        let deep = base.mixed(with: accent, amount: 0.54).mixed(with: kilnCoolDeep, amount: isNight ? 0.34 : 0.22)
        let rim = isNight ? nightGlow.color(opacity: 0.42) : Color(hex: 0xDCF5EE).opacity(0.45)
        let glow = isNight ? member.nightGlowColor : base.mixed(with: nightGlow, amount: 0.35).color()
        return (hi.color(), mid.color(), deep.color(), rim, glow)
    }

    private var accentGlazePalette: (highlight: Color, mid: Color, shadow: Color) {
        let acc = CeramicRGB(hex: member.accentHex)
        let base = CeramicRGB(hex: member.bodyHex)
        let deepKiln = CeramicRGB(hex: 0x0E1822)
        let hi = isNight
            ? acc.mixed(with: base, amount: 0.52).mixed(with: CeramicRGB(hex: 0xEAF3F0), amount: 0.25)
            : acc.mixed(with: base, amount: 0.38).mixed(with: CeramicRGB(hex: 0xFFF9F0), amount: 0.22)
        let mid = isNight ? acc.mixed(with: base, amount: 0.28) : acc
        let lo = acc.mixed(with: deepKiln, amount: 0.45)
        return (hi.color(), mid.color(), lo.color())
    }

    // MARK: - Root Composition

    public var body: some View {
        let gp = glazePalette

        ZStack {
            // 1. 多层柔和径向接地阴影（跳跃唱响时自然收轻收窄，零扁平黑圆）
            ZStack {
                Ellipse()
                    .fill(
                        RadialGradient(
                            stops: [
                                .init(color: Color(hex: 0x051412).opacity(isNight ? 0.46 : 0.16), location: 0.0),
                                .init(color: Color(hex: 0x051412).opacity(isNight ? 0.20 : 0.07), location: 0.55),
                                .init(color: Color(hex: 0x051412).opacity(0.0), location: 1.0)
                            ],
                            center: .center,
                            startRadius: 0,
                            endRadius: isSinging ? 15 : 20
                        )
                    )
                    .frame(width: isSinging ? 28 : 38, height: isSinging ? 7.5 : 9.5)

                Ellipse()
                    .fill(
                        RadialGradient(
                            colors: [
                                Color(hex: 0x040E0D).opacity(isNight ? 0.38 : 0.14),
                                Color(hex: 0x040E0D).opacity(0.0)
                            ],
                            center: .center,
                            startRadius: 0,
                            endRadius: isSinging ? 8 : 11
                        )
                    )
                    .frame(width: isSinging ? 16 : 22, height: 4.8)
            }
            .offset(y: 25.5)

            // 2. 唱响时的多层半透明径向共鸣瓷光晕（彻底取代单一硬描边圆环）
            if isSinging {
                ZStack {
                    Circle()
                        .fill(
                            RadialGradient(
                                stops: [
                                    .init(color: gp.glow.opacity(isNight ? 0.36 : 0.28), location: 0.12),
                                    .init(color: gp.glow.opacity(isNight ? 0.18 : 0.12), location: 0.58),
                                    .init(color: gp.glow.opacity(0.0), location: 1.0)
                                ],
                                center: .center,
                                startRadius: 4,
                                endRadius: 27
                            )
                        )
                        .frame(width: 54, height: 54)

                    Circle()
                        .fill(
                            RadialGradient(
                                stops: [
                                    .init(color: gp.glow.opacity(0.0), location: 0.58),
                                    .init(color: gp.glow.opacity(isNight ? 0.34 : 0.26), location: 0.78),
                                    .init(color: gp.glow.opacity(0.0), location: 1.0)
                                ],
                                center: .center,
                                startRadius: 8,
                                endRadius: 26
                            )
                        )
                        .frame(width: 52, height: 52)
                }
                .offset(y: 1)
            }

            // 3. 七位窑釉微型乐器陶瓷小偶主体
            Group {
                switch member {
                case .taono: taonoBody
                case .doko: dokoBody
                case .plokko: plokkoBody
                case .udo: udoBody
                case .corllo: corlloBody
                case .bomo: bomoBody
                case .tinki: tinkiBody
                }
            }
            .scaleEffect(x: breathScale.width, y: breathScale.height, anchor: .bottom)
            .offset(y: bounceOffsetY)
            .rotationEffect(.degrees(baseTiltDegrees), anchor: .bottom)
        }
        .frame(width: 56, height: 64)
        .animation(reduceMotion ? nil : .spring(response: 0.22, dampingFraction: 0.58), value: isSinging)
        .animation(reduceMotion ? nil : .spring(response: 0.32, dampingFraction: 0.72), value: isMinor)
        .accessibilityHidden(true)
    }

    // MARK: - Cohesive 3D Kiln-Glaze Ceramic Surface Primitives

    /// Sculpted 3D kiln-glazed ceramic form: off-center top-left radial glaze shading, clearcoat specular bloom, and soft lower-right rim bounce (ZERO cartoon outlines!).
    private func sculptedCeramicForm<S: Shape>(
        _ shape: S,
        width: CGFloat,
        height: CGFloat,
        highlight: Color? = nil,
        mid: Color? = nil,
        shadow: Color? = nil,
        rim: Color? = nil
    ) -> some View {
        let gp = glazePalette
        let hi = highlight ?? gp.highlight
        let md = mid ?? gp.mid
        let sh = shadow ?? gp.shadow
        let rb = rim ?? gp.rimBounce
        let maxDim = max(width, height)

        return ZStack {
            // Directional top-left 3D off-center radial glaze fill
            shape
                .fill(
                    RadialGradient(
                        stops: [
                            .init(color: hi, location: 0.0),
                            .init(color: md, location: 0.48),
                            .init(color: sh, location: 1.0)
                        ],
                        center: UnitPoint(x: 0.28, y: 0.22),
                        startRadius: maxDim * 0.03,
                        endRadius: maxDim * 0.92
                    )
                )

            // Delicate translucent top-left clearcoat porcelain specular bloom
            Ellipse()
                .fill(
                    RadialGradient(
                        stops: [
                            .init(color: Color.white.opacity(isNight ? 0.38 : 0.56), location: 0.0),
                            .init(color: Color.white.opacity(isNight ? 0.14 : 0.22), location: 0.48),
                            .init(color: Color.white.opacity(0.0), location: 1.0)
                        ],
                        center: .center,
                        startRadius: 0,
                        endRadius: maxDim * 0.28
                    )
                )
                .frame(width: width * 0.46, height: height * 0.24)
                .rotationEffect(.degrees(-24))
                .offset(x: -width * 0.16, y: -height * 0.24)
                .clipShape(shape)

            // Soft lower-right rim bounce light reflecting the mint-celadon studio air
            Ellipse()
                .fill(
                    RadialGradient(
                        colors: [rb, rb.opacity(0.0)],
                        center: .center,
                        startRadius: 0,
                        endRadius: maxDim * 0.36
                    )
                )
                .frame(width: width * 0.58, height: height * 0.36)
                .rotationEffect(.degrees(-28))
                .offset(x: width * 0.26, y: height * 0.30)
                .clipShape(shape)

            // Whisper-thin translucent Fresnel glaze sheen (0.55pt, zero flat dark cartoon border)
            shape
                .stroke(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(isNight ? 0.28 : 0.42),
                            Color.clear,
                            rb.opacity(0.55)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.65
                )
        }
        .frame(width: width, height: height)
    }

    /// Sculpted 3D kiln-glazed ceramic feet (replaces flat solid capsules).
    private func ceramicFeetPair(spacing: CGFloat, width: CGFloat, height: CGFloat, darkTint: Bool = false) -> some View {
        let ap = accentGlazePalette
        let hi = darkTint ? Color(hex: isNight ? 0x9C8375 : 0x6E4D42) : ap.highlight
        let md = darkTint ? Color(hex: isNight ? 0x6A5044 : 0x452A22) : ap.mid
        let lo = darkTint ? Color(hex: isNight ? 0x35241D : 0x22120E) : ap.shadow
        return HStack(spacing: spacing) {
            ForEach(0..<2, id: \.self) { _ in
                Capsule()
                    .fill(
                        RadialGradient(
                            stops: [
                                .init(color: hi, location: 0.0),
                                .init(color: md, location: 0.55),
                                .init(color: lo, location: 1.0)
                            ],
                            center: UnitPoint(x: 0.32, y: 0.26),
                            startRadius: 0,
                            endRadius: max(width, height) * 0.85
                        )
                    )
                    .frame(width: width, height: height)
            }
        }
    }

    /// Sculpted 3D porcelain or warm kiln-amber acoustic pearl with specular catchlight and optional glow bloom.
    private func ceramicPearl(
        diameter: CGFloat,
        porcelain: Bool = false,
        glowing: Bool = false
    ) -> some View {
        let hi: Color = porcelain
            ? Color(hex: isNight ? 0xF5FBF8 : 0xFFFFFF)
            : Color(hex: 0xFFF7D6)
        let mid: Color = porcelain
            ? Color(hex: isNight ? 0xD3E3DD : 0xEFE8D8)
            : (glowing ? member.nightGlowColor : Color(hex: 0xF2B249))
        let lo: Color = porcelain
            ? Color(hex: isNight ? 0x8BA39D : 0xBFB49E)
            : (glowing ? member.bodyColor : Color(hex: 0xB36718))

        return ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        stops: [
                            .init(color: hi, location: 0.0),
                            .init(color: mid, location: 0.54),
                            .init(color: lo, location: 1.0)
                        ],
                        center: UnitPoint(x: 0.30, y: 0.26),
                        startRadius: 0,
                        endRadius: diameter * 0.78
                    )
                )
                .frame(width: diameter, height: diameter)
                .background {
                    if glowing {
                        Circle()
                            .fill(
                                RadialGradient(
                                    colors: [
                                        member.nightGlowColor.opacity(isSinging ? 0.62 : 0.40),
                                        member.nightGlowColor.opacity(0.0)
                                    ],
                                    center: .center,
                                    startRadius: diameter * 0.15,
                                    endRadius: diameter * (isSinging ? 1.65 : 1.35)
                                )
                            )
                            .frame(width: diameter * 3.1, height: diameter * 3.1)
                    }
                }

            Circle()
                .fill(Color.white.opacity(0.85))
                .frame(width: diameter * 0.26, height: diameter * 0.26)
                .offset(x: -diameter * 0.18, y: -diameter * 0.20)
        }
        .frame(width: diameter, height: diameter)
    }

    // MARK: - Expressive Obsidian-Glaze Eyes (Idle / Gaze / Blink / Singing Happy Arc)

    private func glazedEyes(spacing: CGFloat = 10, yOffset: CGFloat = -2, size: CGFloat = 4.8) -> some View {
        HStack(spacing: spacing) {
            singleEye(size: size)
            singleEye(size: size)
        }
        .offset(x: gazeOffset.width, y: yOffset + gazeOffset.height)
    }

    @ViewBuilder
    private func singleEye(size: CGFloat) -> some View {
        let eyeDeep = Color(hex: 0x0C1716)
        let eyeMid = Color(hex: 0x263C39)

        if isSinging {
            // 陶醉跟唱弯弯笑眼
            SingingEyeArc()
                .stroke(eyeDeep, style: StrokeStyle(lineWidth: 1.7, lineCap: .round))
                .frame(width: size * 1.15, height: size * 0.75)
        } else if isBlinking {
            Capsule()
                .fill(eyeDeep)
                .frame(width: size * 1.1, height: 1.4)
        } else {
            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [eyeMid, eyeDeep],
                            center: UnitPoint(x: 0.30, y: 0.28),
                            startRadius: 0,
                            endRadius: size * 0.75
                        )
                    )
                    .frame(width: size, height: size)

                // 主高光点（左上）
                Circle()
                    .fill(Color.white.opacity(0.95))
                    .frame(width: size * 0.35, height: size * 0.35)
                    .offset(x: -size * 0.17, y: -size * 0.18)

                // 次反光点（右下）
                Circle()
                    .fill(Color(hex: 0xD8F2EC).opacity(0.70))
                    .frame(width: size * 0.18, height: size * 0.18)
                    .offset(x: size * 0.18, y: size * 0.18)
            }
        }
    }

    // MARK: - 1. 陶诺 Taono (赤陶倒钟共鸣铃)

    private var taonoBody: some View {
        ZStack {
            // 顶部双窑瓷铃槌（立体瓷珠 + 赤陶釉柄 + 珠底柔和 AO）
            HStack(spacing: 7) {
                VStack(spacing: -3) {
                    ceramicPearl(diameter: 7.4, porcelain: true, glowing: false)
                        .zIndex(1)
                    sculptedCeramicForm(RoundedRectangle(cornerRadius: 3.4, style: .continuous), width: 6.4, height: 14)
                }
                VStack(spacing: -3) {
                    ceramicPearl(diameter: 7.4, porcelain: true, glowing: false)
                        .zIndex(1)
                    sculptedCeramicForm(RoundedRectangle(cornerRadius: 3.4, style: .continuous), width: 6.4, height: 13)
                }
                .rotationEffect(.degrees(isSinging ? -4 : -13))
            }
            .offset(y: -19)

            ceramicFeetPair(spacing: 10, width: 9, height: 5)
                .offset(y: 22)

            sculptedCeramicForm(RoundedRectangle(cornerRadius: 15, style: .continuous), width: 32, height: 32)
                .offset(y: 5)

            glazedEyes(spacing: 9.5, yOffset: -1)

            // 倒钟内凹共鸣铃口（外沿白瓷环 + 内凹 AO 腔影 + 3D 发光琥珀铃舌珠）
            ZStack {
                Circle()
                    .fill(Color(hex: 0x1A0B0A).opacity(0.28))
                    .frame(width: 13.0, height: 13.0)
                    .offset(x: 0.6, y: 0.8)

                Circle()
                    .fill(
                        RadialGradient(
                            stops: [
                                .init(color: Color(hex: 0xFFFBF2), location: 0.0),
                                .init(color: Color(hex: 0xEFE3CD), location: 0.58),
                                .init(color: Color(hex: 0xC2B299), location: 1.0)
                            ],
                            center: UnitPoint(x: 0.30, y: 0.25),
                            startRadius: 0,
                            endRadius: 8
                        )
                    )
                    .frame(width: 11.8, height: 11.8)

                // 铃口内凹环境光遮蔽暗槽
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [Color(hex: 0x5C221C).opacity(0.65), Color(hex: 0x33110E).opacity(0.85)],
                            center: UnitPoint(x: 0.65, y: 0.68),
                            startRadius: 0,
                            endRadius: 5.5
                        )
                    )
                    .frame(width: 8.6, height: 8.6)

                ceramicPearl(diameter: 6.2, porcelain: false, glowing: isNight || isSinging)
            }
            .offset(x: -3, y: 11)
        }
    }

    // MARK: - 2. 豆叩 Doko (暖杏陶小木鱼)

    private var dokoBody: some View {
        ZStack {
            ceramicFeetPair(spacing: 10, width: 8.4, height: 5)
                .offset(y: 22)

            sculptedCeramicForm(RoundedRectangle(cornerRadius: 14, style: .continuous), width: 32, height: 27)
                .offset(y: 8)

            // 雕刻内凹木鱼共鸣音槽（上唇 AO 阴影 + 内部暖光腔体 + 下沿瓷釉反光）
            ZStack {
                Capsule()
                    .fill(Color(hex: 0x2B1204).opacity(0.45))
                    .frame(width: isSinging ? 18.2 : 15.2, height: 4.0)
                    .offset(y: -0.4)

                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(hex: 0x3D1A06).opacity(0.82),
                                isNight || isSinging ? member.nightGlowColor : Color(hex: 0x994A10)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: isSinging ? 17.0 : 14.0, height: 3.0)

                Capsule()
                    .fill(Color.white.opacity(isNight ? 0.22 : 0.45))
                    .frame(width: isSinging ? 15.0 : 12.0, height: 0.9)
                    .offset(y: 1.7)
            }
            .offset(y: -1)

            glazedEyes(spacing: 9, yOffset: 8, size: 4.5)
        }
    }

    // MARK: - 3. 拍咯 Plokko (珊瑚平衡不倒翁 · 大/小调晴雨表)

    private var plokkoBody: some View {
        let wingAngle: Double = isSinging ? 18 : (isMinor ? -15 : 10)
        let ap = accentGlazePalette
        return ZStack {
            // 釉陶配重不倒翁圆弧底座
            sculptedCeramicForm(
                Ellipse(),
                width: 24.5,
                height: 7.0,
                highlight: ap.highlight,
                mid: ap.mid,
                shadow: ap.shadow
            )
            .offset(y: 22)

            // 左右立体陶瓷平衡小翼（零黑边，随大小调优雅倾摆）
            HStack(spacing: 21.5) {
                sculptedCeramicForm(Capsule(), width: 13.5, height: 7.4)
                    .rotationEffect(.degrees(wingAngle))
                sculptedCeramicForm(Capsule(), width: 13.5, height: 7.4)
                    .rotationEffect(.degrees(-wingAngle))
            }
            .offset(y: 7)

            // 饱满 3D 珊瑚窑瓷球身
            sculptedCeramicForm(Circle(), width: 30, height: 30)
                .offset(y: 6)

            // 额顶微凹嵌珠座 + 3D 发光平衡金珠
            ZStack {
                Circle()
                    .fill(Color(hex: 0x3A0B1D).opacity(0.36))
                    .frame(width: isSinging ? 7.6 : 6.6, height: isSinging ? 7.6 : 6.6)
                    .offset(x: 0.3, y: 0.5)
                ceramicPearl(diameter: isSinging ? 6.0 : 5.2, porcelain: false, glowing: isNight || isSinging)
            }
            .offset(y: -3.5)

            glazedEyes(spacing: 9, yOffset: 6, size: 4.5)
        }
    }

    // MARK: - 4. 呜嘟 Udo (影青瓷小陶笛)

    private var udoBody: some View {
        ZStack {
            ceramicFeetPair(spacing: 9, width: 8.2, height: 4.8)
                .offset(y: 22)

            // 影青瓷蛋形小陶笛主体
            sculptedCeramicForm(Ellipse(), width: 28, height: 32)
                .offset(y: 5)

            // 右侧两枚雕刻内凹陶笛音孔（内凹 AO 深腔影 + 右下瓷沿亮边，唱响/夜色时透出温润内光）
            VStack(spacing: 3.2) {
                ocarinaFingerHole(diameter: 4.6)
                ocarinaFingerHole(diameter: 3.5)
            }
            .offset(x: 8.8, y: -1)

            glazedEyes(spacing: 7.5, yOffset: 5, size: 4.4)
                .offset(x: -2)
        }
    }

    private func ocarinaFingerHole(diameter: CGFloat) -> some View {
        ZStack {
            // 右下微瓷沿亮边
            Circle()
                .fill(Color.white.opacity(isNight ? 0.25 : 0.48))
                .frame(width: diameter + 0.9, height: diameter + 0.9)
                .offset(x: 0.45, y: 0.45)

            // 内凹深影腔体
            Circle()
                .fill(
                    RadialGradient(
                        stops: [
                            .init(color: Color(hex: 0x05281F), location: 0.0),
                            .init(color: isNight || isSinging ? member.nightGlowColor.opacity(0.92) : Color(hex: 0x0B4B3A), location: 0.68),
                            .init(color: Color(hex: 0x031D16), location: 1.0)
                        ],
                        center: UnitPoint(x: 0.34, y: 0.32),
                        startRadius: 0,
                        endRadius: diameter * 0.72
                    )
                )
                .frame(width: diameter, height: diameter)
        }
    }

    // MARK: - 5. 壳咯 Corllo (宣瓷螺旋号角贝)

    private var corlloBody: some View {
        let ap = accentGlazePalette
        return ZStack {
            // 右侧 3D 螺旋釉瓷贝壳涡旋（层层内凹 AO 涡缝 + 温润珍珠共鸣贝心）
            ZStack {
                sculptedCeramicForm(
                    Circle(),
                    width: 20.0,
                    height: 20.0,
                    highlight: ap.highlight,
                    mid: ap.mid,
                    shadow: ap.shadow
                )

                // 外圈涡缝 AO 凹影
                Circle()
                    .fill(Color(hex: 0x061A33).opacity(0.42))
                    .frame(width: 13.4, height: 13.4)
                    .offset(x: 0.4, y: 0.5)

                sculptedCeramicForm(Circle(), width: 12.2, height: 12.2)

                // 内心涡缝 AO 凹影
                Circle()
                    .fill(Color(hex: 0x071F3D).opacity(0.40))
                    .frame(width: isSinging ? 8.4 : 7.0, height: isSinging ? 8.4 : 7.0)
                    .offset(x: 0.3, y: 0.4)

                ceramicPearl(diameter: isSinging ? 7.2 : 6.0, porcelain: false, glowing: isNight || isSinging)
            }
            .offset(x: 13, y: -3)

            ceramicFeetPair(spacing: 9, width: 8.2, height: 4.8, darkTint: true)
                .offset(y: 22)

            sculptedCeramicForm(Ellipse(), width: 26, height: 33)
                .offset(x: -2, y: 5)

            glazedEyes(spacing: 7.5, yOffset: 3, size: 4.4)
                .offset(x: -4)
        }
    }

    // MARK: - 6. 钵莫 Bomo (焙赭陶小手碟)

    private var bomoBody: some View {
        ZStack {
            ceramicFeetPair(spacing: 11, width: 8.6, height: 4.8, darkTint: true)
                .offset(y: 22)

            // 宽圆穹顶紫釉陶瓷小手碟身躯
            sculptedCeramicForm(Ellipse(), width: 34, height: 25)
                .offset(y: 8)

            // 顶冠手碟中心音穹（外圈微凹 AO 阴环 + 居中微凸金釉音顶）
            ZStack {
                Ellipse()
                    .fill(Color(hex: 0x180C36).opacity(0.42))
                    .frame(width: isSinging ? 22.0 : 19.8, height: 7.0)
                    .offset(y: 0.5)

                if isNight || isSinging {
                    Ellipse()
                        .fill(
                            RadialGradient(
                                colors: [member.nightGlowColor.opacity(isSinging ? 0.55 : 0.32), member.nightGlowColor.opacity(0.0)],
                                center: .center,
                                startRadius: 2,
                                endRadius: 15
                            )
                        )
                        .frame(width: 28, height: 14)
                }

                Ellipse()
                    .fill(
                        RadialGradient(
                            stops: [
                                .init(color: Color(hex: 0xFFF8DF), location: 0.0),
                                .init(color: isNight || isSinging ? member.nightGlowColor : Color(hex: 0xF3CB7A), location: 0.54),
                                .init(color: isNight || isSinging ? member.bodyColor : Color(hex: 0xB88234), location: 1.0)
                            ],
                            center: UnitPoint(x: 0.36, y: 0.28),
                            startRadius: 0,
                            endRadius: 12
                        )
                    )
                    .frame(width: isSinging ? 20.0 : 18.0, height: 5.8)
            }
            .offset(y: -2)

            glazedEyes(spacing: 10, yOffset: 9, size: 4.4)
        }
    }

    // MARK: - 7. 叮尖 Tinki (窑赭陶踮脚尖芽)

    private var tinkiBody: some View {
        ZStack {
            // 顶部细长雕塑釉茎 + 发光 3D 琥珀象牙共鸣尖珠
            VStack(spacing: -1.5) {
                ceramicPearl(diameter: 7.4, porcelain: false, glowing: isNight || isSinging)
                    .zIndex(1)
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [Color(hex: 0xE6B96E), Color(hex: 0x7A4E0C)],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: 2.6, height: 6.5)
            }
            .offset(y: -17.5)

            // 纤巧修长 3D 琥珀瓷音柱身躯
            sculptedCeramicForm(Capsule(), width: 22, height: 32)
                .offset(y: 5)

            // 顶茎插槽微小 AO 接触影
            Ellipse()
                .fill(Color(hex: 0x452603).opacity(0.32))
                .frame(width: 6.5, height: 2.2)
                .offset(y: -10.5)

            glazedEyes(spacing: 7, yOffset: 2, size: 4.3)
        }
    }
}

private struct SingingEyeArc: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        p.addQuadCurve(
            to: CGPoint(x: rect.maxX, y: rect.maxY),
            control: CGPoint(x: rect.midX, y: rect.minY - 1.5)
        )
        return p
    }
}
