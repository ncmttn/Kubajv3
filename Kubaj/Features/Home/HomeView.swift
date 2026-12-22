import SwiftUI

struct HomeView: View {
    @Bindable var viewModel: HomeViewModel
    var onViewFullHistory: () -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) private var colorScheme
    @Environment(AppPreferences.self) private var preferences

    @State private var isHollowPresented = false
    @State private var showClearConfirm = false
    @State private var entryToDelete: UUID?
    @State private var isKeyboardVisible = false

    var body: some View {
        VStack(spacing: 0) {
            homeHeader

            ScrollView {
                VStack(spacing: KubajMetric.sectionSpacing) {
                    inputSection
                    calculateActions
                    if isKeyboardVisible {
                        keyboardSummaryStrip
                            .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                    KubajStatsCard(
                        totalVolume: DisplayFormatting.volume(viewModel.totalVolumeM3),
                        logsCount: "\(viewModel.totalLogsCount)",
                        onReset: {
                            showClearConfirm = true
                        }
                    )
                    .id("statsCard")
                    recentSection
                }
                .padding(.horizontal, KubajMetric.horizontalPadding)
                .padding(.top, KubajMetric.sectionSpacing)
                .padding(.bottom, isKeyboardVisible ? 16 : 120)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .background(KubajThemeColors.background(colorScheme))
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button(L10n.Home.keyboardNext) {
                    advanceFocus()
                }
                .fontWeight(.semibold)
            }
        }
        .onAppear {
            viewModel.preferences = preferences
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
            withAnimation(.easeInOut(duration: 0.2)) {
                isKeyboardVisible = true
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            withAnimation(.easeInOut(duration: 0.2)) {
                isKeyboardVisible = false
            }
        }
        .onChange(of: preferences.defaultCalculationMethod) { _, _ in
            viewModel.focusedInputField = viewModel.primaryDiameterField
        }
        .onChange(of: isHollowPresented) { _, presented in
            if presented {
                viewModel.focusedInputField = nil
            }
        }
        .onChange(of: viewModel.isFolderSelectionPresented) { _, presented in
            if presented {
                viewModel.focusedInputField = nil
            }
        }
        .sheet(isPresented: $viewModel.isFolderSelectionPresented) {
            FolderSelectionView { folder in
                if viewModel.saveEntries(to: folder, modelContext: modelContext) {
                    HapticFeedback.heavy()
                }
            }
        }
        .sheet(isPresented: $isHollowPresented) {
            HollowCalculationView(
                onAdd: { outer, inner, length, quantity in
                    viewModel.addHollowEntry(
                        outerDiameterCm: outer,
                        innerDiameterCm: inner,
                        lengthM: length,
                        quantity: quantity
                    )
                    HapticFeedback.medium()
                },
                onAddDiameter: { diameter, length, quantity in
                    viewModel.addEquivalentEntry(
                        diameterCm: diameter,
                        lengthM: length,
                        quantity: quantity
                    )
                    HapticFeedback.medium()
                }
            )
        }
        .confirmationDialog(
            L10n.Home.confirmClearTitle,
            isPresented: $showClearConfirm,
            titleVisibility: .visible
        ) {
            Button(L10n.Home.confirmClearAction, role: .destructive) {
                viewModel.clearAllEntries()
                HapticFeedback.medium()
            }
            Button(L10n.Common.cancel, role: .cancel) {}
        } message: {
            Text(L10n.Home.confirmClearMessage)
        }
        .confirmationDialog(
            L10n.Home.confirmDeleteTitle,
            isPresented: isDeleteConfirmationPresented,
            titleVisibility: .visible
        ) {
            Button(L10n.Home.confirmDeleteAction, role: .destructive) {
                if let id = entryToDelete {
                    viewModel.deleteEntry(id: id)
                    HapticFeedback.heavy()
                }
                entryToDelete = nil
            }
            Button(L10n.Common.cancel, role: .cancel) {
                entryToDelete = nil
            }
        } message: {
            Text(L10n.Home.confirmDeleteMessage)
        }
        .alert(
            L10n.App.name,
            isPresented: isSaveErrorPresented
        ) {
            Button(L10n.Common.done, role: .cancel) {
                viewModel.lastSaveErrorMessage = nil
            }
        } message: {
            Text(viewModel.lastSaveErrorMessage ?? "")
        }
    }

    private var isDeleteConfirmationPresented: Binding<Bool> {
        Binding(
            get: { entryToDelete != nil },
            set: { if !$0 { entryToDelete = nil } }
        )
    }

    private var isSaveErrorPresented: Binding<Bool> {
        Binding(
            get: { viewModel.lastSaveErrorMessage != nil },
            set: { if !$0 { viewModel.lastSaveErrorMessage = nil } }
        )
    }

    private var homeHeader: some View {
        HStack {
            HStack(spacing: 12) {
                Image(systemName: "tree.fill")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(KubajColor.primary)

                Text(L10n.App.name)
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(KubajThemeColors.textHeading(colorScheme))
                    .tracking(-1)
            }

            Spacer()

            Button {
                viewModel.isFolderSelectionPresented = true
            } label: {
                Image(systemName: "square.and.arrow.down")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(viewModel.canSave ? KubajColor.primary : KubajThemeColors.textMuted(colorScheme))
                    .frame(width: 32, height: 32)
                    .background(KubajThemeColors.inputBackground(colorScheme), in: Circle())
            }
            .disabled(!viewModel.canSave)
        }
        .padding(.horizontal, KubajMetric.horizontalPadding)
        .padding(.top, 16)
        .padding(.bottom, 17)
        .background(.ultraThinMaterial)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(KubajThemeColors.borderSubtle(colorScheme))
                .frame(height: 1)
        }
    }

    private var inputSection: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
            ForEach(viewModel.inputFieldsForCurrentFormula, id: \.self) { field in
                inputField(for: field)
            }
        }
    }

    @ViewBuilder
    private func inputField(for field: HomeInputField) -> some View {
        switch field {
        case .diameter:
            KubajInputField(
                title: L10n.Home.diameterCm,
                text: $viewModel.diameterInput,
                keyboard: .decimalPad,
                trailingActionTitle: L10n.Home.diameterIncrement,
                onTrailingAction: {
                    viewModel.incrementDiameter()
                    HapticFeedback.light()
                },
                isFocused: viewModel.focusedInputField == .diameter,
                selectAllOnFocus: true,
                selectAllTrigger: viewModel.diameterSelectAllTrigger,
                returnKeyType: viewModel.nextField(after: .diameter) == nil ? .done : .next,
                onBeginEditing: {
                    viewModel.focusedInputField = .diameter
                    viewModel.shouldSelectAllOnDiameterFocus = false
                },
                onSubmit: { advanceFrom(.diameter) }
            )
        case .topDiameter:
            KubajInputField(
                title: L10n.Home.topDiameterCm,
                text: $viewModel.topDiameterInput,
                isFocused: viewModel.focusedInputField == .topDiameter,
                selectAllOnFocus: true,
                selectAllTrigger: viewModel.diameterSelectAllTrigger,
                returnKeyType: viewModel.nextField(after: .topDiameter) == nil ? .done : .next,
                onBeginEditing: {
                    viewModel.focusedInputField = .topDiameter
                    viewModel.shouldSelectAllOnDiameterFocus = false
                },
                onSubmit: { advanceFrom(.topDiameter) }
            )
        case .buttDiameter:
            KubajInputField(
                title: L10n.Home.buttDiameterCm,
                text: $viewModel.buttDiameterInput,
                isFocused: viewModel.focusedInputField == .buttDiameter,
                selectAllOnFocus: true,
                returnKeyType: viewModel.nextField(after: .buttDiameter) == nil ? .done : .next,
                onBeginEditing: {
                    viewModel.focusedInputField = .buttDiameter
                },
                onSubmit: { advanceFrom(.buttDiameter) }
            )
        case .midDiameter:
            KubajInputField(
                title: L10n.Home.midDiameterCm,
                text: $viewModel.midDiameterInput,
                isFocused: viewModel.focusedInputField == .midDiameter,
                selectAllOnFocus: true,
                returnKeyType: viewModel.nextField(after: .midDiameter) == nil ? .done : .next,
                onBeginEditing: {
                    viewModel.focusedInputField = .midDiameter
                },
                onSubmit: { advanceFrom(.midDiameter) }
            )
        case .width:
            KubajInputField(
                title: L10n.Lumber.widthCm,
                text: $viewModel.widthInput,
                isFocused: viewModel.focusedInputField == .width,
                selectAllOnFocus: true,
                selectAllTrigger: viewModel.diameterSelectAllTrigger,
                returnKeyType: viewModel.nextField(after: .width) == nil ? .done : .next,
                onBeginEditing: {
                    viewModel.focusedInputField = .width
                    viewModel.shouldSelectAllOnDiameterFocus = false
                },
                onSubmit: { advanceFrom(.width) }
            )
        case .thickness:
            KubajInputField(
                title: L10n.Lumber.thicknessCm,
                text: $viewModel.thicknessInput,
                isFocused: viewModel.focusedInputField == .thickness,
                selectAllOnFocus: true,
                returnKeyType: viewModel.nextField(after: .thickness) == nil ? .done : .next,
                onBeginEditing: {
                    viewModel.focusedInputField = .thickness
                },
                onSubmit: { advanceFrom(.thickness) }
            )
        case .length:
            KubajInputField(
                title: L10n.Home.lengthM,
                text: $viewModel.lengthInput,
                isFocused: viewModel.focusedInputField == .length,
                selectAllOnFocus: true,
                returnKeyType: viewModel.nextField(after: .length) == nil ? .done : .next,
                onBeginEditing: {
                    viewModel.focusedInputField = .length
                },
                onSubmit: { advanceFrom(.length) }
            )
        case .quantity:
            KubajInputField(
                title: L10n.Home.quantity,
                text: $viewModel.quantityInput,
                keyboard: .numberPad,
                isFocused: viewModel.focusedInputField == .quantity,
                selectAllOnFocus: true,
                returnKeyType: .done,
                onBeginEditing: {
                    viewModel.focusedInputField = .quantity
                },
                onSubmit: {
                    viewModel.focusedInputField = nil
                }
            )
        }
    }

    private var calculateActions: some View {
        HStack(spacing: 12) {
            KubajOutlineCapsuleButton(
                title: L10n.Home.calculateHollow,
                systemImage: "circle.dotted"
            ) {
                isHollowPresented = true
            }

            KubajPrimaryButton(
                title: L10n.Home.calculate,
                isEnabled: viewModel.canCalculate
            ) {
                viewModel.addEntryFromInput()
                HapticFeedback.light()
            }
        }
    }

    private var keyboardSummaryStrip: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                HStack(spacing: 6) {
                    Text(L10n.Home.totalVolume)
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(KubajThemeColors.textSecondary(colorScheme))
                        .textCase(.uppercase)
                    Text("\(DisplayFormatting.volume(viewModel.totalVolumeM3)) m³")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(KubajColor.primary)
                }

                Spacer()

                HStack(spacing: 4) {
                    Text(L10n.Home.logsCount)
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(KubajThemeColors.textSecondary(colorScheme))
                        .textCase(.uppercase)
                    Text("\(viewModel.totalLogsCount)")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(KubajThemeColors.textHeading(colorScheme))
                }
            }

            let latestEntries = Array(viewModel.sortedEntries.prefix(2))
            if !latestEntries.isEmpty {
                Rectangle()
                    .fill(KubajThemeColors.borderSubtle(colorScheme))
                    .frame(height: 1)

                VStack(spacing: 4) {
                    ForEach(latestEntries) { entry in
                        HStack(spacing: 8) {
                            Text("Ø \(LogEntryDisplay.diameterLabel(for: entry))")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(KubajThemeColors.textPrimary(colorScheme))
                            Text("\(DisplayFormatting.length(entry.lengthM)) m")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(KubajThemeColors.textSecondary(colorScheme))
                            Text("×\(entry.quantity)")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(KubajThemeColors.textSecondary(colorScheme))
                            Spacer()
                            Text("\(DisplayFormatting.volume(entry.totalVolumeM3)) m³")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(KubajColor.primary)
                        }
                    }
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(KubajThemeColors.surface(colorScheme), in: RoundedRectangle(cornerRadius: KubajMetric.cornerRadiusMedium))
        .overlay {
            RoundedRectangle(cornerRadius: KubajMetric.cornerRadiusMedium)
                .stroke(KubajThemeColors.borderSubtle(colorScheme), lineWidth: 1)
        }
    }

    private var recentSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text(L10n.Home.recentAdditions)
                    .font(KubajFont.sectionTitle())
                    .foregroundStyle(KubajThemeColors.textHeading(colorScheme))

                Spacer()
            }

            if viewModel.sortedEntries.isEmpty {
                Text(L10n.Home.emptyState)
                    .font(.subheadline)
                    .foregroundStyle(KubajThemeColors.textMuted(colorScheme))
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 32)
            } else {
                let entries = viewModel.sortedEntries
                let lengthBands = LengthBandIndices.compute(for: entries.map(\.lengthM))
                VStack(spacing: 0) {
                    KubajLogTableHeader()
                    ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
                        KubajLogTableRow(
                            rowNumber: entries.count - index,
                            lengthM: entry.lengthM,
                            quantity: entry.quantity,
                            diameterLabel: LogEntryDisplay.diameterLabel(for: entry),
                            volumeM3: entry.totalVolumeM3,
                            lengthBandIndex: lengthBands[index],
                            showsHollowBadge: LogEntryDisplay.isHollow(entry),
                            showsLumberBadge: LogEntryDisplay.isLumber(entry),
                            onIncrease: {
                                viewModel.increaseQuantity(id: entry.id)
                                HapticFeedback.light()
                            },
                            onDecrease: {
                                viewModel.decreaseQuantity(id: entry.id)
                                HapticFeedback.medium()
                            },
                            onDelete: {
                                entryToDelete = entry.id
                            }
                        )
                        .id(entry.id)
                        if index < entries.count - 1 {
                            Rectangle()
                                .fill(KubajThemeColors.borderSubtle(colorScheme))
                                .frame(height: 1)
                        }
                    }
                }
                .background(KubajThemeColors.surface(colorScheme), in: RoundedRectangle(cornerRadius: KubajMetric.cornerRadiusMedium))
            }

            Button(action: onViewFullHistory) {
                Text(L10n.Home.openGrouping)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(KubajColor.primary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
            }
        }
    }

    private func advanceFocus() {
        guard let current = viewModel.focusedInputField else {
            viewModel.focusedInputField = viewModel.inputFieldsForCurrentFormula.first
            return
        }
        advanceFrom(current)
    }

    private func advanceFrom(_ field: HomeInputField) {
        if let next = viewModel.nextField(after: field) {
            viewModel.focusedInputField = next
        } else {
            viewModel.focusedInputField = nil
        }
    }
}

#Preview {
    HomeView(viewModel: HomeViewModel(), onViewFullHistory: {})
        .environment(AppPreferences.shared)
        .modelContainer(for: [Folder.self, LogRecord.self], inMemory: true)
}
