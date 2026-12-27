import SwiftUI

private struct Playground: NSViewRepresentable {
    let view: CatView
    func makeNSView(context: Context) -> CatView { view }
    func updateNSView(_ nsView: CatView, context: Context) {}
}

private struct SoftButton: ButtonStyle {
    @State private var hovered = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(.primary.opacity(configuration.isPressed ? 0.14 : hovered ? 0.09 : 0.045),
                        in: RoundedRectangle(cornerRadius: 8))
            .contentShape(Rectangle())
            .onHover { hovered = $0 }
    }
}

struct Controls: View {
    @Bindable var session: Session
    @Environment(\.colorScheme) private var scheme

    func makePopoverController() -> NSViewController {
        let controller = NSHostingController(rootView: self)
        // Give AppKit the SwiftUI size before it positions the popover under the status item.
        controller.sizingOptions = [.preferredContentSize]
        return controller
    }

    private var tint: Color {
        scheme == .dark ? Color(red: 0.72, green: 0.72, blue: 1) : Color(red: 0.31, green: 0.30, blue: 0.74)
    }

    var body: some View {
        VStack(spacing: 14) {
            HStack(spacing: 7) {
                Image(systemName: "pawprint.fill").foregroundStyle(tint).font(.system(size: 18))
                Text("Elsa Cursor").font(.system(size: 19, weight: .bold, design: .rounded))
                Spacer()
                Button { session.paused.toggle() } label: {
                    Label(session.paused ? "다시 시작" : "일시 정지",
                          systemImage: session.paused ? "play.fill" : "pause.fill")
                        .font(.system(size: 12, weight: .medium))
                        .padding(.horizontal, 11).frame(height: 27)
                }
                .buttonStyle(SoftButton())
                .help("메뉴 막대의 고양이를 우클릭해도 전환됩니다")
            }

            VStack(spacing: 6) {
                Playground(view: session.playground)
                    .frame(width: 328, height: 128)
                    .clipShape(RoundedRectangle(cornerRadius: 13))
                    .help("마우스를 움직이거나 클릭해서 Elsa와 놀아 보세요")
                    .accessibilityLabel("옥상에서 Elsa와 놀기")
                HStack(spacing: 6) {
                    trick("걷기", "pawprint.fill", .move)
                    trick("왼발", "arrow.left", .left)
                    trick("오른발", "arrow.right", .right)
                    trick("양발", "hands.clap.fill", .bothPaws)
                }
                HStack(spacing: 6) {
                    trick("실뭉치", "circle.hexagongrid.fill", .yarn)
                    trick("로딩", "hourglass", .load)
                    trick("구르기", "arrow.triangle.2.circlepath", .up)
                    trick("야옹", "speaker.wave.2.fill", .volume)
                }
                HStack(spacing: 6) {
                    trick("골골", "heart.fill", .gentle)
                    trick("어질", "star.fill", .dizzy)
                    trick("낮잠", "moon.zzz.fill", .nap)
                    trick("기지개", "sunrise.fill", .stretch)
                }
                HStack(spacing: 6) {
                    trick("인사", "hand.wave.fill", .paw)
                    trick("점프", "arrow.up", .jump)
                    trick("그루밍", "sparkles", .groom)
                    trick("갸웃", "questionmark", .curious)
                }
            }

            HStack(spacing: 8) {
                ForEach(Mode.allCases, id: \.self) { mode in
                    let selected = session.mode == mode
                    Button { session.mode = mode } label: {
                        HStack(spacing: 6) {
                            HStack(spacing: -8) {
                                ForEach(mode.cats, id: \.self) { cat in
                                    Image(decorative: session.art.sprite(cat, Pose(0, 0)), scale: 1)
                                        .resizable().scaledToFit().frame(width: 30, height: 33)
                                        .shadow(color: .black.opacity(0.26), radius: 1, y: 1)
                                }
                            }
                            Text(mode.title).font(.system(size: 13, weight: .semibold))
                        }
                        .frame(maxWidth: .infinity, minHeight: 49)
                        .foregroundStyle(selected ? tint : .primary)
                        .background(selected ? tint.opacity(0.13) : Color.primary.opacity(0.04),
                                    in: RoundedRectangle(cornerRadius: 11))
                        .overlay(RoundedRectangle(cornerRadius: 11)
                            .strokeBorder(selected ? tint : .primary.opacity(0.11), lineWidth: selected ? 1.5 : 1))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }

            HStack(spacing: 12) {
                Label("크기", systemImage: "arrow.up.left.and.arrow.down.right")
                Slider(value: Binding(get: { session.height }, set: { session.height = $0.rounded() }), in: 36...96)
                    .labelsHidden().accessibilityLabel("고양이 크기")
                    .accessibilityValue("\(Int(session.height))포인트")
                Text("\(Int(session.height)) pt").monospacedDigit()
                    .foregroundStyle(.secondary).frame(width: 44, alignment: .trailing)
            }
            HStack {
                Label("울음소리", systemImage: session.sound ? "speaker.wave.2.fill" : "speaker.slash.fill")
                Spacer()
                Text("더블 클릭 · 음량 변경").font(.system(size: 12)).foregroundStyle(.secondary)
                Toggle("울음소리", isOn: $session.sound)
                    .toggleStyle(.switch).controlSize(.small).labelsHidden()
            }
            HStack {
                Label("버튼 인식", systemImage: "cursorarrow.click.2")
                Spacer()
                if session.accessibility {
                    Label("손쉬운 사용 켜짐", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(tint).font(.system(size: 12))
                } else {
                    Text("창 버튼만").foregroundStyle(.secondary).font(.system(size: 12))
                    Button("손쉬운 사용 설정") { session.openAccessibility() }
                        .controlSize(.small)
                }
            }
            .help("다른 앱의 버튼에 앞발을 맞추려면 손쉬운 사용에서 Elsa Cursor를 허용해 주세요")
            Divider()
            HStack {
                Text("드래그하면 실뭉치, 마우스를 흔들면 골골")
                    .foregroundStyle(.secondary)
                Spacer()
                Button { NSApplication.shared.terminate(nil) } label: {
                    Label("종료", systemImage: "power")
                }
                .buttonStyle(.plain)
                .keyboardShortcut("q")
            }
            .font(.system(size: 12))
        }
        .font(.system(size: 13, weight: .medium))
        .tint(tint)
        .padding(16)
        .frame(width: 360)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private func trick(_ name: String, _ symbol: String, _ action: Reaction) -> some View {
        Button { session.play(action) } label: {
            HStack(spacing: 5) {
                Image(systemName: symbol).foregroundStyle(tint)
                Text(name)
            }
            .font(.system(size: 12, weight: .medium))
            .frame(maxWidth: .infinity, minHeight: 30)
        }
        .buttonStyle(SoftButton())
    }
}
