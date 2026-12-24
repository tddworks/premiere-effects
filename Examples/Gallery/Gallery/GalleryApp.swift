import PremiereEffects
import SwiftUI

@main
struct GalleryApp: App {
    var body: some Scene {
        WindowGroup {
            Gallery()
                .preferredColorScheme(.dark)
        }
    }
}

struct Gallery: View {
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    Section {
                        SampleLink("Shield", hint: "Liquid & glass") {
                            ProtectionShield {
                                Circle().fill(.white).colorEffect(ShaderLibrary.shieldCore(.boundingRect))
                                    .scaleEffect(0.74)
                            }
                            .allowsHitTesting(false)
                        } destination: {
                            ShieldStudy()
                        }
                    } header: {
                        Text("Interactions")
                    }

                    Section {
                        SampleLink("Foil", hint: "Iridescent finish") {
                            FoilCard(position: 0.55)
                                .rotationEffect(.degrees(-12))
                        } destination: {
                            FoilStudy()
                        }
                    } header: {
                        Text("Materials")
                    }

                    Section {
                        SampleLink("Iris", hint: "Circular reveal") {
                            Landscape(night: false)
                                .overlay { Landscape(night: true).offset(x: 48).clipShape(.circle) }
                                .clipShape(.circle)
                        } destination: {
                            IrisStudy()
                        }
                    } header: {
                        Text("Transitions")
                    }
                }
                .font(.headline)
                .padding(.horizontal, 20)
                .padding(.vertical)
            }
            .navigationTitle("Premiere Effects")
        }
    }
}

private struct SampleLink<Preview: View, Destination: View>: View {
    let name: LocalizedStringKey
    let hint: LocalizedStringKey
    let preview: Preview
    let destination: () -> Destination

    init(
        _ name: LocalizedStringKey, hint: LocalizedStringKey,
        @ViewBuilder preview: () -> Preview, @ViewBuilder destination: @escaping () -> Destination
    ) {
        self.name = name
        self.hint = hint
        self.preview = preview()
        self.destination = destination
    }

    var body: some View {
        NavigationLink {
            destination()
                .navigationTitle(name)
                .navigationBarTitleDisplayMode(.inline)
        } label: {
            HStack(spacing: 14) {
                preview.frame(width: 110, height: 110).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 5) {
                    Text(name).font(.title2.bold())
                    Text(hint).font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").foregroundStyle(.secondary)
            }
            .padding(16)
            .background(.white.opacity(0.08), in: .rect(cornerRadius: 26))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}

#Preview { Gallery() }
