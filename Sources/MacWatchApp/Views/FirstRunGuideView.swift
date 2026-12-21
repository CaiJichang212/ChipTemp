import MacWatchCore
import SwiftUI

struct FirstRunGuideView: View {
    let context: FirstRunGuideContext
    let language: AppLanguage
    let onContinue: (FirstRunGuideConfiguration) -> Void

    @State private var configuration: FirstRunGuideConfiguration

    init(
        context: FirstRunGuideContext,
        initialSettings: AppSettings,
        onContinue: @escaping (FirstRunGuideConfiguration) -> Void
    ) {
        self.context = context
        self.language = initialSettings.language
        self.onContinue = onContinue
        _configuration = State(initialValue: FirstRunGuideConfiguration(settings: initialSettings))
    }

    var body: some View {
        let localizer = AppLocalizer.resolve(language: language)

        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text(localizer.string("firstRun.title"))
                    .font(.title2.weight(.semibold))

                Text(localizer.string("firstRun.intro"))
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text(localizer.string("firstRun.deviceRecognition"))
                    .font(.headline)

                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .top, spacing: 12) {
                        Text(localizer.string("firstRun.model", context.readableModelName ?? "--"))
                            .font(.footnote)
                            .help(context.modelHelpText ?? "--")
                            .frame(maxWidth: .infinity, alignment: .leading)

                        Text(localizer.string("firstRun.chip", context.chipName ?? "--"))
                            .font(.footnote)
                            .frame(maxWidth: .infinity, alignment: .leading)

                        Text(localizer.string(
                            "firstRun.compatibilityStatus",
                            context.isSupportedTargetMachine
                                ? localizer.string("firstRun.compatibility.inScope")
                                : localizer.string("firstRun.compatibility.outOfScope")
                        ))
                        .font(.footnote)
                        .foregroundStyle(context.isSupportedTargetMachine ? .primary : .secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    Divider()

                    Text(localizer.firstRunSupportMessage(context: context))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .padding(12)
                .temperatureCardSurface(cornerRadius: 8, useMaterial: true)
            }

            Divider()

            VStack(alignment: .leading, spacing: 4) {
                Text(localizer.string("firstRun.privacy"))
                    .font(.headline)
                Text(localizer.string("firstRun.privacyBody"))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Divider()

            VStack(alignment: .leading, spacing: 10) {
                Text(localizer.string("firstRun.initialConfiguration"))
                    .font(.headline)

                Picker(localizer.string("firstRun.temperatureUnit"), selection: $configuration.temperatureUnit) {
                    Text(localizer.temperatureUnitLabel(.celsius)).tag(TemperatureUnit.celsius)
                    Text(localizer.temperatureUnitLabel(.fahrenheit)).tag(TemperatureUnit.fahrenheit)
                }
                .pickerStyle(.segmented)

                Picker(localizer.string("firstRun.menuBarDisplay"), selection: $configuration.menuBarDisplayMetric) {
                    Text(localizer.menuBarMetricLabel(.hottest)).tag(MenuBarDisplayMetric.hottest)
                    Text(localizer.menuBarMetricLabel(.cpu)).tag(MenuBarDisplayMetric.cpu)
                    Text(localizer.menuBarMetricLabel(.gpu)).tag(MenuBarDisplayMetric.gpu)
                    Text(localizer.menuBarMetricLabel(.ssd)).tag(MenuBarDisplayMetric.ssd)
                    Text(localizer.menuBarMetricLabel(.battery)).tag(MenuBarDisplayMetric.battery)
                }

                Picker(localizer.string("firstRun.refreshInterval"), selection: $configuration.refreshInterval) {
                    Text(localizer.refreshIntervalLabel(.fiveSeconds)).tag(RefreshInterval.fiveSeconds)
                    Text(localizer.refreshIntervalLabel(.tenSeconds)).tag(RefreshInterval.tenSeconds)
                    Text(localizer.refreshIntervalLabel(.thirtySeconds)).tag(RefreshInterval.thirtySeconds)
                }
                .pickerStyle(.segmented)
            }

            HStack {
                Spacer()
                Button(localizer.string("firstRun.startMonitoring")) {
                    onContinue(configuration)
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
            }
        }
        .onAppear {
            AcceptanceCoordinator.shared.recordViewAppeared(.firstRunGuide)
        }
        .padding(20)
        .frame(width: 500)
    }
}
