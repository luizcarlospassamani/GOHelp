//
//  ContentView.swift
//  testemedapp
//
//  Created by Luiz Carlos Passamani Filho on 19/04/26.
//

import FirebaseFirestore
import SwiftUI
import UserNotifications

struct ContentView: View {
    @Environment(\.scenePhase) private var scenePhase

    enum ScreenMode: String, CaseIterable, Identifiable {
        case login = "Login"
        case register = "Cadastro"

        var id: String { rawValue }
    }

    private enum ResolutionFilter: String, CaseIterable, Identifiable {
        case all = "Todos"
        case unresolved = "Nao resolvidos"
        case resolved = "Resolvidos"

        var id: String { rawValue }
    }

    private enum LoggedInScreen {
        case patients
        case resolvedHistory
        case archivedPatients
    }

    private enum ArchivedStatusFilter: String, CaseIterable, Identifiable {
        case all = "Todos"
        case active = "Ativos"
        case inactive = "Inativos"

        var id: String { rawValue }
    }

    private struct LoggedInUser {
        let id: String
        let name: String
        let email: String
    }

    private struct Patient: Identifiable {
        let id: String
        let documentPath: String
        var name: String
        var gpa: String
        var ig: String
        var hpp: String
        var tv: String
        var others: String
        var room: String
        var sector: String
        var medications: [String]
        var medicationStartDates: [String: Date]
        var createdAt: Date?
        var updatedAt: Date?
        var inactivatedAt: Date?
        var isResolved: Bool
        var isDeleted: Bool

        init(
            id: String,
            documentPath: String,
            name: String,
            gpa: String,
            ig: String,
            hpp: String,
            tv: String,
            others: String,
            room: String,
            sector: String,
            medications: [String],
            medicationStartDates: [String: Date],
            createdAt: Date?,
            updatedAt: Date?,
            inactivatedAt: Date?,
            isResolved: Bool,
            isDeleted: Bool
        ) {
            self.id = id
            self.documentPath = documentPath
            self.name = name
            self.gpa = gpa
            self.ig = ig
            self.hpp = hpp
            self.tv = tv
            self.others = others
            self.room = room
            self.sector = sector
            self.medications = medications
            self.medicationStartDates = medicationStartDates
            self.createdAt = createdAt
            self.updatedAt = updatedAt
            self.inactivatedAt = inactivatedAt
            self.isResolved = isResolved
            self.isDeleted = isDeleted
        }

        init?(document: DocumentSnapshot) {
            guard let data = document.data(),
                  let name = data["name"] as? String,
                  let room = data["room"] as? String,
                  let sector = data["sector"] as? String,
                  let medications = data["medications"] as? [String],
                  let isResolved = data["isResolved"] as? Bool else {
                return nil
            }

            let createdAt = ((data["createdAt"] as? Timestamp) ?? (data["updatedAt"] as? Timestamp))?.dateValue()
            let medicationStartDates = (data["medicationStartDates"] as? [String: Timestamp] ?? [:]).reduce(into: [String: Date]()) { partialResult, item in
                partialResult[item.key] = item.value.dateValue()
            }

            self.init(
                id: document.documentID,
                documentPath: document.reference.path,
                name: name,
                gpa: data["gpa"] as? String ?? "",
                ig: data["ig"] as? String ?? "",
                hpp: data["hpp"] as? String ?? "",
                tv: data["tv"] as? String ?? "",
                others: data["others"] as? String ?? "",
                room: room,
                sector: sector,
                medications: medications,
                medicationStartDates: medications.reduce(into: [String: Date]()) { partialResult, medication in
                    partialResult[medication] = medicationStartDates[medication] ?? createdAt ?? Date()
                },
                createdAt: createdAt,
                updatedAt: (data["updatedAt"] as? Timestamp)?.dateValue(),
                inactivatedAt: (data["inactivatedAt"] as? Timestamp)?.dateValue(),
                isResolved: isResolved,
                isDeleted: data["isDeleted"] as? Bool ?? false
            )
        }
    }

    private struct PatientDraft {
        var id: String?
        var documentPath: String?
        var createdAt = Date()
        var name = ""
        var gpa = ""
        var ig = ""
        var hpp = ""
        var tv = ""
        var others = ""
        var roomWing = roomWingOptions[0]
        var roomNumber = roomNumberOptions[0]
        var sector = sectorOptions[0]
        var isDeleted = false
        var medications: Set<String> = []
        var medicationStartDates: [String: Date] = [:]

        init() {}

        init(patient: Patient) {
            id = patient.id
            documentPath = patient.documentPath
            createdAt = patient.createdAt ?? Date()
            name = patient.name
            gpa = patient.gpa
            ig = patient.ig
            hpp = patient.hpp
            tv = patient.tv
            others = patient.others
            let parsedRoom = ContentView.parseRoom(patient.room)
            roomWing = parsedRoom.wing
            roomNumber = parsedRoom.number
            sector = patient.sector
            isDeleted = patient.isDeleted
            medications = Set(patient.medications)
            medicationStartDates = patient.medicationStartDates
        }
    }

    private struct PatientHistoryEntry: Identifiable {
        let id: String
        let action: String
        let editorName: String
        let timestamp: Date?
        let summary: String

        init?(document: QueryDocumentSnapshot) {
            let data = document.data()

            guard let action = data["action"] as? String else {
                return nil
            }

            self.id = document.documentID
            self.action = action
            self.editorName = data["editorName"] as? String ?? data["editorEmail"] as? String ?? "Usuario"
            self.timestamp = (data["timestamp"] as? Timestamp)?.dateValue()
            self.summary = data["summary"] as? String ?? ""
        }
    }

    private struct ArchivedPatient: Identifiable {
        let id: String
        let originalDocumentPath: String
        let name: String
        let gpa: String
        let ig: String
        let hpp: String
        let tv: String
        let others: String
        let room: String
        let sector: String
        let medications: [String]
        let createdAt: Date?
        let updatedAt: Date?
        let archivedAt: Date?
        let isResolved: Bool
        let isDeleted: Bool

        init?(document: DocumentSnapshot) {
            guard let data = document.data(),
                  let name = data["name"] as? String,
                  let room = data["room"] as? String,
                  let sector = data["sector"] as? String,
                  let medications = data["medications"] as? [String],
                  let originalDocumentPath = data["originalDocumentPath"] as? String,
                  let isResolved = data["isResolved"] as? Bool else {
                return nil
            }

            self.id = document.documentID
            self.originalDocumentPath = originalDocumentPath
            self.name = name
            self.gpa = data["gpa"] as? String ?? ""
            self.ig = data["ig"] as? String ?? ""
            self.hpp = data["hpp"] as? String ?? ""
            self.tv = data["tv"] as? String ?? ""
            self.others = data["others"] as? String ?? ""
            self.room = room
            self.sector = sector
            self.medications = medications
            self.createdAt = (data["createdAt"] as? Timestamp)?.dateValue()
            self.updatedAt = (data["updatedAt"] as? Timestamp)?.dateValue()
            self.archivedAt = (data["archivedAt"] as? Timestamp)?.dateValue()
            self.isResolved = isResolved
            self.isDeleted = data["isDeleted"] as? Bool ?? false
        }
    }

    private static let roomWingOptions = Array("ABCDEFGHIJKLM").map(String.init) + ["PP"]
    private static let roomNumberOptions = ["1", "2", "3"]
    private static let sectorOptions = ["Pre-parto", "Admissao", "Enfermaria", "Centro cirurgico", "Pendencias gerais"]
    private static let medicationOptions = [
        "Misoprostol 3/3horas",
        "Misoprostol 4/4horas",
        "BCF 1/1horas",
        "CTG 3/3horas",
        "teste 1/1minuto"
    ]
    @State private var mode: ScreenMode = .login
    @State private var name = ""
    @State private var email = ""
    @State private var password = ""
    @State private var statusMessage = "Preencha email e senha."
    @State private var isLoading = false
    @State private var notificationPermissionRequested = false
    @State private var notificationsMuted = false
    @State private var loggedInUser: LoggedInUser?
    @State private var loggedInScreen: LoggedInScreen = .patients
    @State private var patientsListener: ListenerRegistration?

    @State private var patients: [Patient] = []
    @State private var archivedPatients: [ArchivedPatient] = []
    @State private var isPatientSheetPresented = false
    @State private var patientDraft = PatientDraft()
    @State private var patientHistory: [PatientHistoryEntry] = []
    @State private var patientHistoryStatus = "Sem historico."
    @State private var patientStatusMessage = "Nenhum paciente carregado."
    @State private var isSearchVisible = false
    @State private var searchText = ""
    @State private var resolutionFilter: ResolutionFilter = .unresolved
    @State private var isArchiveConfirmationPresented = false
    @State private var archivedStatusFilter: ArchivedStatusFilter = .all
    @State private var archivedStartDate = Calendar.current.date(byAdding: .day, value: -30, to: Date()) ?? Date()
    @State private var archivedEndDate = Date()

    private let database = Firestore.firestore()

    private var roomWingOptions: [String] { Self.roomWingOptions }
    private var roomNumberOptions: [String] { Self.roomNumberOptions }
    private var sectorOptions: [String] { Self.sectorOptions }
    private var medicationOptions: [String] { Self.medicationOptions }

    private static func parseRoom(_ room: String) -> (wing: String, number: String) {
        let trimmedRoom = room.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let number = String(trimmedRoom.suffix(1))
        let wing = String(trimmedRoom.dropLast())

        return (
            wing: roomWingOptions.contains(wing) ? wing : String(trimmedRoom.prefix(1)),
            number: roomNumberOptions.contains(number) ? number : roomNumberOptions[0]
        )
    }

    private var draftRoom: String {
        patientDraft.roomWing + patientDraft.roomNumber
    }

    private var resolvedHistoryCutoff: Date {
        Date().addingTimeInterval(-(24 * 60 * 60))
    }

    private func isRecentResolvedPatient(_ patient: Patient) -> Bool {
        guard patient.isResolved else { return false }
        guard let updatedAt = patient.updatedAt else { return true }
        return updatedAt >= resolvedHistoryCutoff
    }

    private func isHistoricalResolvedPatient(_ patient: Patient) -> Bool {
        guard patient.isResolved else { return false }
        guard let updatedAt = patient.updatedAt else { return false }
        return updatedAt < resolvedHistoryCutoff
    }

    private func isHistoricalPatient(_ patient: Patient) -> Bool {
        patient.isDeleted || isHistoricalResolvedPatient(patient)
    }

    private var filteredPatients: [Patient] {
        patients.filter { patient in
            guard !patient.isDeleted else { return false }
            guard !isHistoricalPatient(patient) else { return false }
            let resolutionMatches: Bool

            switch resolutionFilter {
            case .all:
                resolutionMatches = true
            case .unresolved:
                resolutionMatches = !patient.isResolved
            case .resolved:
                resolutionMatches = patient.isResolved
            }

            return resolutionMatches && matchesSearch(patient)
        }
        .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    private var resolvedHistoryPatients: [Patient] {
        patients
            .filter { patient in
                isHistoricalPatient(patient) && matchesSearch(patient)
            }
            .sorted { left, right in
                let leftDate = left.inactivatedAt ?? left.updatedAt ?? .distantPast
                let rightDate = right.inactivatedAt ?? right.updatedAt ?? .distantPast
                return leftDate > rightDate
            }
    }

    private func matchesSearch(_ patient: Patient) -> Bool {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !query.isEmpty else { return true }

        let searchableFields = [
            patient.name,
            patient.room,
            patient.sector,
            patient.gpa,
            patient.ig,
            patient.hpp,
            patient.tv,
            patient.others,
            patient.medications.joined(separator: " ")
        ]

        return searchableFields.contains { field in
            field.localizedCaseInsensitiveContains(query)
        }
    }

    private var patientsBySector: [(sector: String, patients: [Patient])] {
        groupedPatientsBySector(filteredPatients)
    }

    private var resolvedHistoryPatientsBySector: [(sector: String, patients: [Patient])] {
        groupedPatientsBySector(resolvedHistoryPatients)
    }

    private var filteredArchivedPatients: [ArchivedPatient] {
        archivedPatients
            .filter { archivedPatient in
                let createdAt = archivedPatient.createdAt ?? .distantPast
                let normalizedStartDate = Calendar.current.startOfDay(for: archivedStartDate)
                let normalizedEndDate = Calendar.current.date(bySettingHour: 23, minute: 59, second: 59, of: archivedEndDate) ?? archivedEndDate

                guard createdAt >= normalizedStartDate && createdAt <= normalizedEndDate else { return false }

                let statusMatches: Bool

                switch archivedStatusFilter {
                case .all:
                    statusMatches = true
                case .active:
                    statusMatches = !archivedPatient.isDeleted
                case .inactive:
                    statusMatches = archivedPatient.isDeleted
                }

                guard statusMatches else { return false }

                let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)

                guard !query.isEmpty else { return true }

                let searchableFields = [
                    archivedPatient.name,
                    archivedPatient.room,
                    archivedPatient.sector,
                    archivedPatient.gpa,
                    archivedPatient.ig,
                    archivedPatient.hpp,
                    archivedPatient.tv,
                    archivedPatient.others,
                    archivedPatient.medications.joined(separator: " ")
                ]

                return searchableFields.contains { field in
                    field.localizedCaseInsensitiveContains(query)
                }
            }
            .sorted { left, right in
                let leftDate = left.archivedAt ?? left.updatedAt ?? .distantPast
                let rightDate = right.archivedAt ?? right.updatedAt ?? .distantPast
                return leftDate > rightDate
            }
    }

    private var archivedTotalCount: Int { filteredArchivedPatients.count }
    private var archivedActiveCount: Int { filteredArchivedPatients.filter { !$0.isDeleted }.count }
    private var archivedInactiveCount: Int { filteredArchivedPatients.filter { $0.isDeleted }.count }

    private var archivedPatientsBySector: [(sector: String, patients: [ArchivedPatient])] {
        let sectorOrder = [
            "Pre-parto",
            "Admissao",
            "Enfermaria",
            "Centro cirurgico",
            "Pendencias gerais"
        ]

        return Dictionary(grouping: filteredArchivedPatients, by: \.sector)
            .map { (sector: $0.key, patients: $0.value.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }) }
            .sorted {
                let leftIndex = sectorOrder.firstIndex(of: $0.sector) ?? Int.max
                let rightIndex = sectorOrder.firstIndex(of: $1.sector) ?? Int.max
                return leftIndex < rightIndex
            }
    }

    private func groupedPatientsBySector(_ patients: [Patient]) -> [(sector: String, patients: [Patient])] {
        let sectorOrder = [
            "Pre-parto",
            "Admissao",
            "Enfermaria",
            "Centro cirurgico",
            "Pendencias gerais"
        ]

        return Dictionary(grouping: patients, by: \.sector)
            .map { (sector: $0.key, patients: $0.value.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }) }
            .sorted {
                let leftIndex = sectorOrder.firstIndex(of: $0.sector) ?? Int.max
                let rightIndex = sectorOrder.firstIndex(of: $1.sector) ?? Int.max
                return leftIndex < rightIndex
            }
    }

    private var backgroundGradient: LinearGradient {
        LinearGradient(
            colors: [
                Color(red: 1.0, green: 0.95, blue: 0.97),
                Color(red: 0.99, green: 0.88, blue: 0.92)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    private var cardBackground: Color {
        Color.white.opacity(0.72)
    }

    private var primaryTextColor: Color {
        Color(red: 0.24, green: 0.18, blue: 0.22)
    }

    private var secondaryTextColor: Color {
        Color(red: 0.38, green: 0.30, blue: 0.35)
    }

    private var accentPink: Color {
        Color(red: 0.84, green: 0.29, blue: 0.52)
    }

    private var softPink: Color {
        Color(red: 0.96, green: 0.79, blue: 0.86)
    }

    private func sectorColor(_ sector: String) -> Color {
        switch sector {
        case "Pre-parto":
            return accentPink
        case "Enfermaria":
            return Color(red: 0.55, green: 0.38, blue: 0.76)
        case "Centro cirurgico":
            return Color(red: 0.91, green: 0.52, blue: 0.25)
        case "Admissao":
            return Color(red: 0.25, green: 0.55, blue: 0.86)
        case "Pendencias gerais":
            return Color(red: 0.84, green: 0.22, blue: 0.24)
        default:
            return accentPink
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if let user = loggedInUser {
                    switch loggedInScreen {
                    case .patients:
                        patientListView(for: user)
                    case .resolvedHistory:
                        resolvedHistoryView()
                    case .archivedPatients:
                        archivedPatientsView()
                    }
                } else {
                    authForm
                }
            }
            .padding(.horizontal)
            .padding(.bottom)
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if loggedInUser != nil {
                    ToolbarItem(placement: .topBarLeading) {
                        Menu {
                            Button("Tela inicial") {
                                loggedInScreen = .patients
                            }

                            Button("Historico Pacientes Resolvidos") {
                                loggedInScreen = .resolvedHistory
                            }

                            Button("Pacientes Arquivados") {
                                loggedInScreen = .archivedPatients
                            }

                            Button("Sair") {
                                logout()
                            }
                        } label: {
                            Image(systemName: "line.3.horizontal")
                                .font(.headline)
                                .foregroundStyle(primaryTextColor)
                                .frame(width: 32, height: 32)
                                .background(cardBackground)
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                        }
                    }

                    ToolbarItem(placement: .topBarTrailing) {
                        HStack(spacing: 8) {
                            if isSearchVisible {
                                HStack(spacing: 6) {
                                    Image(systemName: "magnifyingglass")
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(primaryTextColor)

                                    TextField("Buscar", text: $searchText)
                                        .textInputAutocapitalization(.never)
                                        .autocorrectionDisabled()
                                        .font(.subheadline)
                                        .foregroundStyle(primaryTextColor)
                                        .frame(width: 110)

                                    Button {
                                        withAnimation(.easeInOut(duration: 0.18)) {
                                            isSearchVisible = false
                                            searchText = ""
                                        }
                                    } label: {
                                        Image(systemName: "xmark")
                                            .font(.caption.weight(.bold))
                                            .foregroundStyle(secondaryTextColor)
                                    }
                                    .buttonStyle(.plain)
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 7)
                                .background(cardBackground)
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 10)
                                        .stroke(softPink.opacity(0.55), lineWidth: 1)
                                )
                                .accessibilityLabel("Buscar pacientes")
                            } else {
                                Button {
                                    withAnimation(.easeInOut(duration: 0.18)) {
                                        isSearchVisible = true
                                    }
                                } label: {
                                    Image(systemName: "magnifyingglass")
                                        .font(.headline)
                                        .foregroundStyle(primaryTextColor)
                                        .frame(width: 32, height: 32)
                                        .background(cardBackground)
                                        .clipShape(RoundedRectangle(cornerRadius: 10))
                                }
                                .accessibilityLabel("Buscar pacientes")
                            }

                            Button {
                                patientDraft = PatientDraft()
                                isPatientSheetPresented = true
                            } label: {
                                Image(systemName: "plus")
                                    .font(.headline)
                                    .foregroundStyle(accentPink)
                                    .frame(width: 32, height: 32)
                                    .background(cardBackground)
                                    .clipShape(RoundedRectangle(cornerRadius: 10))
                            }
                            .accessibilityLabel("Novo paciente")

                            Button {
                                Task {
                                    await loadPatients()
                                }
                            } label: {
                                Image(systemName: "arrow.clockwise")
                                    .font(.headline)
                                    .foregroundStyle(primaryTextColor)
                                    .frame(width: 32, height: 32)
                                    .background(cardBackground)
                                    .clipShape(RoundedRectangle(cornerRadius: 10))
                            }
                            .accessibilityLabel("Atualizar pacientes")

                            Button {
                                Task {
                                    await toggleNotificationsMuted()
                                }
                            } label: {
                                Image(systemName: notificationsMuted ? "bell.slash.fill" : "bell.fill")
                                    .font(.headline)
                                    .foregroundStyle(notificationsMuted ? secondaryTextColor : accentPink)
                                    .frame(width: 32, height: 32)
                                    .background(cardBackground)
                                    .clipShape(RoundedRectangle(cornerRadius: 10))
                            }
                            .accessibilityLabel(notificationsMuted ? "Desmutar notificacoes" : "Mutar notificacoes")
                        }
                    }
                }
            }
        }
        .tint(accentPink)
        .background(backgroundGradient.ignoresSafeArea())
        .task {
            await requestNotificationPermissionAfterInitialRender()
        }
        .task(id: loggedInUser?.id) {
            if loggedInUser != nil {
                startPatientsListener()
            } else {
                stopPatientsListener()
            }
        }
        .onChange(of: scenePhase) { _, newPhase in
            guard loggedInUser != nil else { return }

            switch newPhase {
            case .active:
                Task {
                    await loadPatients()
                }
            case .background:
                Task {
                    await refreshNotificationsFromCurrentPatients()
                }
            default:
                break
            }
        }
        .sheet(isPresented: $isPatientSheetPresented) {
            NavigationStack {
                patientForm
            }
        }
        .alert("Arquivar pacientes antigos?", isPresented: $isArchiveConfirmationPresented) {
            Button("Cancelar", role: .cancel) {}
            Button("Arquivar", role: .destructive) {
                Task {
                    await archiveHistoricalPatients()
                }
            }
        } message: {
            Text("Essa acao move todos os pacientes antigos desta tela para Pacientes Arquivados.")
        }
    }

    private var authForm: some View {
        AuthFormView(
            mode: $mode,
            name: $name,
            email: $email,
            password: $password,
            isLoading: isLoading,
            statusMessage: statusMessage,
            primaryTextColor: primaryTextColor,
            secondaryTextColor: secondaryTextColor,
            accentPink: accentPink,
            softPink: softPink,
            isActionDisabled: isLoading || (mode == .register ? normalizedName.isEmpty : false) || normalizedEmail.isEmpty || password.isEmpty,
            onSubmit: {
                Task {
                    if mode == .login {
                        await login()
                    } else {
                        await register()
                    }
                }
            }
        )
    }

    private func patientListView(for user: LoggedInUser) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Picker("Resolucao", selection: $resolutionFilter) {
                ForEach(ResolutionFilter.allCases) { item in
                    Text(item.rawValue).tag(item)
                }
            }
            .pickerStyle(.segmented)

            if isLoading {
                ProgressView("Sincronizando...")
                    .tint(accentPink)
            }

            List {
                ForEach(patientsBySector, id: \.sector) { group in
                    Section {
                        ForEach(group.patients) { patient in
                            HStack(alignment: .top, spacing: 8) {
                                RoundedRectangle(cornerRadius: 2)
                                    .fill(sectorColor(group.sector))
                                    .frame(width: 4)

                                VStack(alignment: .leading, spacing: -1.5) {
                                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                                        Text(patient.name)
                                            .font(.headline)
                                            .strikethrough(patient.isResolved, color: primaryTextColor)
                                            .foregroundStyle(primaryTextColor)

                                        Spacer(minLength: 4)

                                        resolvedCheckbox(for: patient)
                                    }

                                    patientInfoRow("Quarto", value: patient.room)
                                    patientInfoRow("GPA", value: patient.gpa)
                                    patientInfoRow("IG", value: patient.ig)
                                    patientInfoRow("HPP", value: patient.hpp)
                                    patientInfoRow("TV", value: patient.tv)
                                    patientInfoRow("Outros", value: patient.others)
                                    patientInfoRow("Medicamentos", value: patient.medications.joined(separator: ", "))
                                    if let createdAt = patient.createdAt {
                                        patientInfoRow(
                                            "Cadastrado",
                                            value: formattedPatientCreationDate(createdAt)
                                        )
                                    }
                                }
                            }
                            .padding(.vertical, 2)
                            .contentShape(RoundedRectangle(cornerRadius: 18))
                            .onTapGesture {
                                openPatient(patient)
                            }
                            .listRowBackground(cardBackground)
                            .listRowInsets(EdgeInsets(top: 1, leading: 0, bottom: 1, trailing: 0))
                        }
                    } header: {
                        HStack {
                            Text(group.sector)
                                .font(.caption.weight(.bold))
                                .foregroundStyle(Color.white)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 4)
                                .background(sectorColor(group.sector))
                                .clipShape(Capsule())

                            Spacer()
                        }
                        .padding(.leading, -12)
                    }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(.clear)
            .listSectionSpacing(0)
            .refreshable {
                await loadPatients()
            }
        }
        .padding(.top, -6)
        .padding()
        .background(cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 24))
        .overlay(
            RoundedRectangle(cornerRadius: 24)
                .stroke(softPink.opacity(0.8), lineWidth: 1)
        )
        .task(id: user.id) {
            await loadPatients()
        }
    }

    private func resolvedHistoryView() -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Historico Pacientes Resolvidos")
                    .font(.title3.bold())
                    .foregroundStyle(primaryTextColor)

                Spacer()

                Button("Arquivar tudo") {
                    isArchiveConfirmationPresented = true
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(resolvedHistoryPatients.isEmpty ? Color.gray : Color.red)
                .clipShape(Capsule())
                .disabled(resolvedHistoryPatients.isEmpty || isLoading)
            }

            if isLoading {
                ProgressView("Sincronizando...")
                    .tint(accentPink)
            }

            List {
                ForEach(resolvedHistoryPatientsBySector, id: \.sector) { group in
                    Section {
                        ForEach(group.patients) { patient in
                            HStack(alignment: .top, spacing: 8) {
                                RoundedRectangle(cornerRadius: 2)
                                    .fill(sectorColor(group.sector))
                                    .frame(width: 4)

                                VStack(alignment: .leading, spacing: -1.5) {
                                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                                        Text(patient.name)
                                            .font(.headline)
                                            .strikethrough(patient.isResolved || patient.isDeleted, color: primaryTextColor)
                                            .foregroundStyle(primaryTextColor)

                                        Spacer(minLength: 4)

                                        if patient.isDeleted {
                                            Text("Inativado")
                                                .font(.caption2.weight(.bold))
                                                .foregroundStyle(Color.white)
                                                .padding(.horizontal, 8)
                                                .padding(.vertical, 3)
                                                .background(Color.gray)
                                                .clipShape(Capsule())
                                        }
                                    }

                                    patientInfoRow("Quarto", value: patient.room)
                                    patientInfoRow("GPA", value: patient.gpa)
                                    patientInfoRow("IG", value: patient.ig)
                                    patientInfoRow("HPP", value: patient.hpp)
                                    patientInfoRow("TV", value: patient.tv)
                                    patientInfoRow("Outros", value: patient.others)
                                    patientInfoRow("Medicamentos", value: patient.medications.joined(separator: ", "))

                                    if let createdAt = patient.createdAt {
                                        patientInfoRow("Cadastrado", value: formattedPatientCreationDate(createdAt))
                                    }

                                    if let updatedAt = patient.updatedAt {
                                        patientInfoRow(
                                            "Ultima edicao",
                                            value: updatedAt.formatted(date: .abbreviated, time: .shortened)
                                        )
                                    }
                                }
                            }
                            .padding(.vertical, 2)
                            .contentShape(RoundedRectangle(cornerRadius: 18))
                            .onTapGesture {
                                openPatient(patient)
                            }
                            .listRowBackground(patient.isDeleted ? Color(.systemGray5) : cardBackground)
                            .listRowInsets(EdgeInsets(top: 1, leading: 0, bottom: 1, trailing: 0))
                        }
                    } header: {
                        HStack {
                            Text(group.sector)
                                .font(.caption.weight(.bold))
                                .foregroundStyle(Color.white)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 4)
                                .background(sectorColor(group.sector))
                                .clipShape(Capsule())

                            Spacer()
                        }
                        .padding(.leading, -12)
                    }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(.clear)
            .listSectionSpacing(0)
            .refreshable {
                await loadPatients()
            }
        }
        .padding(.top, -6)
        .padding()
        .background(cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 24))
        .overlay(
            RoundedRectangle(cornerRadius: 24)
                .stroke(softPink.opacity(0.8), lineWidth: 1)
        )
    }

    private func archivedPatientsView() -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Pacientes Arquivados")
                .font(.title3.bold())
                .foregroundStyle(primaryTextColor)

            if isLoading {
                ProgressView("Sincronizando...")
                    .tint(accentPink)
            }

            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    archivedCounterCard(title: "Total", value: archivedTotalCount, color: accentPink)
                    archivedCounterCard(title: "Ativos", value: archivedActiveCount, color: Color.green)
                    archivedCounterCard(title: "Inativos", value: archivedInactiveCount, color: Color.gray)
                }

                Picker("Status", selection: $archivedStatusFilter) {
                    ForEach(ArchivedStatusFilter.allCases) { item in
                        Text(item.rawValue).tag(item)
                    }
                }
                .pickerStyle(.segmented)

                VStack(alignment: .leading, spacing: 8) {
                    DatePicker(
                        "Cadastrado de",
                        selection: $archivedStartDate,
                        in: ...archivedEndDate,
                        displayedComponents: [.date]
                    )

                    DatePicker(
                        "Cadastrado até",
                        selection: $archivedEndDate,
                        in: archivedStartDate...Date(),
                        displayedComponents: [.date]
                    )
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(cardBackground)
                .clipShape(RoundedRectangle(cornerRadius: 18))
            }

            List {
                ForEach(archivedPatientsBySector, id: \.sector) { group in
                    Section {
                        ForEach(group.patients) { patient in
                            HStack(alignment: .top, spacing: 8) {
                                RoundedRectangle(cornerRadius: 2)
                                    .fill(sectorColor(group.sector))
                                    .frame(width: 4)

                                VStack(alignment: .leading, spacing: -1.5) {
                                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                                        Text(patient.name)
                                            .font(.headline)
                                            .strikethrough(true, color: primaryTextColor)
                                            .foregroundStyle(primaryTextColor)

                                        Spacer(minLength: 4)

                                        if patient.isDeleted {
                                            Text("Inativado")
                                                .font(.caption2.weight(.bold))
                                                .foregroundStyle(Color.white)
                                                .padding(.horizontal, 8)
                                                .padding(.vertical, 3)
                                                .background(Color.gray)
                                                .clipShape(Capsule())
                                        }
                                    }

                                    patientInfoRow("Quarto", value: patient.room)
                                    patientInfoRow("GPA", value: patient.gpa)
                                    patientInfoRow("IG", value: patient.ig)
                                    patientInfoRow("HPP", value: patient.hpp)
                                    patientInfoRow("TV", value: patient.tv)
                                    patientInfoRow("Outros", value: patient.others)
                                    patientInfoRow("Medicamentos", value: patient.medications.joined(separator: ", "))

                                    if let createdAt = patient.createdAt {
                                        patientInfoRow("Cadastrado", value: formattedPatientCreationDate(createdAt))
                                    }

                                    if let archivedAt = patient.archivedAt {
                                        patientInfoRow("Arquivado em", value: formattedPatientCreationDate(archivedAt))
                                    }
                                }
                            }
                            .padding(.vertical, 2)
                            .listRowBackground(patient.isDeleted ? Color(.systemGray5) : cardBackground)
                            .listRowInsets(EdgeInsets(top: 1, leading: 0, bottom: 1, trailing: 0))
                        }
                    } header: {
                        HStack {
                            Text(group.sector)
                                .font(.caption.weight(.bold))
                                .foregroundStyle(Color.white)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 4)
                                .background(sectorColor(group.sector))
                                .clipShape(Capsule())

                            Spacer()
                        }
                        .padding(.leading, -12)
                    }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(.clear)
            .listSectionSpacing(0)
            .refreshable {
                await loadArchivedPatients()
            }
        }
        .padding(.top, -6)
        .padding()
        .background(cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 24))
        .overlay(
            RoundedRectangle(cornerRadius: 24)
                .stroke(softPink.opacity(0.8), lineWidth: 1)
        )
        .task {
            await loadArchivedPatients()
        }
    }

    private func patientInfoRow(_ label: String, value: String) -> some View {
        let trimmedValue = value.trimmingCharacters(in: .whitespacesAndNewlines)

        return HStack(alignment: .top, spacing: 6) {
            Text("\(label):")
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(primaryTextColor)

            Text(trimmedValue.isEmpty ? "-" : trimmedValue)
                .font(.system(size: 12.5))
                .foregroundStyle(secondaryTextColor)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, -0.5)
        .lineSpacing(0.5)
    }

    private func archivedCounterCard(title: String, value: Int, color: Color) -> some View {
        VStack(spacing: 4) {
            Text("\(value)")
                .font(.title3.bold())
                .foregroundStyle(primaryTextColor)

            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(color)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 18))
    }

    private func resolvedCheckbox(for patient: Patient) -> some View {
        Button {
            Task {
                await setResolved(!patient.isResolved, for: patient)
            }
        } label: {
            HStack(spacing: 6) {
                Text("Resolvido")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(primaryTextColor)

                RoundedRectangle(cornerRadius: 6)
                    .stroke(patient.isResolved ? Color.green : secondaryTextColor, lineWidth: 1.5)
                    .frame(width: 16, height: 16)
                    .overlay {
                        if patient.isResolved {
                            Image(systemName: "checkmark")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundStyle(Color.green)
                        }
                    }
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Color(.systemGray6))
            .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private var patientForm: some View {
        Form {
            Section("Paciente") {
                TextField("Nome", text: $patientDraft.name)
                TextField("GPA", text: $patientDraft.gpa)
                TextField("IG", text: $patientDraft.ig)
                TextField("HPP", text: $patientDraft.hpp)
                TextField("TV", text: $patientDraft.tv)
                TextField("Outros", text: $patientDraft.others, axis: .vertical)

                HStack(spacing: 12) {
                    Picker("Quarto", selection: $patientDraft.roomWing) {
                        ForEach(roomWingOptions, id: \.self) { wing in
                            Text(wing).tag(wing)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    Picker("Numero", selection: $patientDraft.roomNumber) {
                        ForEach(roomNumberOptions, id: \.self) { number in
                            Text(number).tag(number)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(maxWidth: 140)
                }

                Picker("Setor", selection: $patientDraft.sector) {
                    ForEach(sectorOptions, id: \.self) { sector in
                        Text(sector).tag(sector)
                    }
                }

                DatePicker(
                    "Cadastrado",
                    selection: $patientDraft.createdAt,
                    displayedComponents: [.date, .hourAndMinute]
                )
            }

            Section("Medicamentos e alertas") {
                ForEach(medicationOptions, id: \.self) { medication in
                    Toggle(
                        medication,
                        isOn: Binding(
                            get: { patientDraft.medications.contains(medication) },
                            set: { isSelected in
                                if isSelected {
                                    patientDraft.medications.insert(medication)
                                    if patientDraft.medicationStartDates[medication] == nil {
                                        patientDraft.medicationStartDates[medication] = Date()
                                    }
                                } else {
                                    patientDraft.medications.remove(medication)
                                    patientDraft.medicationStartDates.removeValue(forKey: medication)
                                }
                            }
                        )
                    )
                }
            }

            Section("Status do paciente") {
                Picker("Paciente", selection: $patientDraft.isDeleted) {
                    Text("Ativo").tag(false)
                    Text("Inativo").tag(true)
                }
                .pickerStyle(.segmented)
                .colorMultiply(patientDraft.isDeleted ? .red : .green)
            }

            if patientDraft.id != nil {
                Section("Historico de edicao") {
                    if patientHistory.isEmpty {
                        Text(patientHistoryStatus)
                            .foregroundStyle(secondaryTextColor)
                    } else {
                        ForEach(patientHistory) { entry in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(entry.action)
                                    .font(.headline)
                                    .foregroundStyle(primaryTextColor)

                                Text(entry.editorName)
                                    .font(.subheadline)
                                    .foregroundStyle(secondaryTextColor)

                                if let timestamp = entry.timestamp {
                                    Text(timestamp.formatted(date: .abbreviated, time: .shortened))
                                        .font(.caption)
                                        .foregroundStyle(secondaryTextColor)
                                }

                                if !entry.summary.isEmpty {
                                    Text(entry.summary)
                                        .font(.caption)
                                        .foregroundStyle(secondaryTextColor)
                                }
                            }
                            .padding(.vertical, 4)
                        }
                    }
                }
            }
        }
        .navigationTitle(patientDraft.id == nil ? "Novo paciente" : "Editar paciente")
        .scrollContentBackground(.hidden)
        .background(backgroundGradient.ignoresSafeArea())
        .task(id: patientDraft.id) {
            await loadPatientHistoryIfNeeded()
        }
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancelar") {
                    isPatientSheetPresented = false
                }
            }

            ToolbarItem(placement: .confirmationAction) {
                Button("Salvar") {
                    Task {
                        await savePatient()
                    }
                }
                .disabled(isLoading || patientDraft.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
    }

    private func logout() {
        stopPatientsListener()
        stopAllNotifications()
        notificationsMuted = true
        loggedInScreen = .patients
        loggedInUser = nil
        patients = []
        archivedPatients = []
        patientHistory = []
        patientDraft = PatientDraft()
        password = ""
        name = ""
        statusMessage = "Voce saiu da conta."
        patientStatusMessage = "Nenhum paciente carregado."
        patientHistoryStatus = "Sem historico."
        mode = .login
    }

    private func openPatient(_ patient: Patient) {
        patientDraft = PatientDraft(patient: patient)
        patientHistory = []
        patientHistoryStatus = "Carregando historico..."
        isPatientSheetPresented = true
    }

    private var normalizedEmail: String {
        email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    private var normalizedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func login() async {
        let credentials = await MainActor.run { () -> (email: String, password: String)? in
            guard !normalizedEmail.isEmpty, !password.isEmpty else {
                statusMessage = "Informe email e senha."
                return nil
            }

            isLoading = true
            statusMessage = "Verificando usuario..."
            return (normalizedEmail, password)
        }

        guard let credentials else { return }

        do {
            let snapshot = try await database.collection("users")
                .whereField("email", isEqualTo: credentials.email)
                .limit(to: 1)
                .getDocuments()

            guard let document = snapshot.documents.first else {
                await MainActor.run {
                    statusMessage = "Usuario nao encontrado."
                    isLoading = false
                }
                return
            }

            let storedPassword = document.data()["password"] as? String ?? ""
            let storedName = document.data()["name"] as? String

            guard storedPassword == credentials.password else {
                await MainActor.run {
                    statusMessage = "Senha incorreta."
                    isLoading = false
                }
                return
            }

            await MainActor.run {
                loggedInUser = LoggedInUser(
                    id: document.documentID,
                    name: (storedName?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false ? storedName! : credentials.email),
                    email: credentials.email
                )
                notificationsMuted = false
                loggedInScreen = .patients
                statusMessage = "Login realizado com sucesso."
                isLoading = false
            }
        } catch {
            await MainActor.run {
                statusMessage = "Erro ao fazer login: \(error.localizedDescription)"
                isLoading = false
            }
        }
    }

    private func register() async {
        let credentials = await MainActor.run { () -> (name: String, email: String, password: String)? in
            guard !normalizedName.isEmpty, !normalizedEmail.isEmpty, !password.isEmpty else {
                statusMessage = "Nome, email e senha sao obrigatorios."
                return nil
            }

            isLoading = true
            statusMessage = "Verificando cadastro..."
            return (normalizedName, normalizedEmail, password)
        }

        guard let credentials else { return }

        do {
            let snapshot = try await database.collection("users")
                .whereField("email", isEqualTo: credentials.email)
                .limit(to: 1)
                .getDocuments()

            guard snapshot.documents.isEmpty else {
                await MainActor.run {
                    statusMessage = "Esse email ja esta cadastrado."
                    isLoading = false
                }
                return
            }

            try await database.collection("users").addDocument(data: [
                "name": credentials.name,
                "email": credentials.email,
                "password": credentials.password,
                "createdAt": Timestamp(date: .now)
            ])

            await MainActor.run {
                statusMessage = "Cadastro realizado com sucesso. Agora voce pode entrar."
                name = ""
                password = ""
                mode = .login
                isLoading = false
            }
        } catch {
            await MainActor.run {
                statusMessage = "Erro ao cadastrar: \(error.localizedDescription)"
                isLoading = false
            }
        }
    }

    private func loadPatients() async {
        let shouldLoad = await MainActor.run { () -> Bool in
            guard loggedInUser != nil else { return false }
            isLoading = true
            patientStatusMessage = "Carregando pacientes..."
            return true
        }

        guard shouldLoad else { return }

        do {
            let snapshot = try await database.collectionGroup("patients").getDocuments()
            let loadedPatients = snapshot.documents.compactMap(Patient.init(document:))
            await applyPatientUpdates(loadedPatients)
            await MainActor.run {
                isLoading = false
            }
        } catch {
            await MainActor.run {
                patientStatusMessage = "Erro ao carregar pacientes: \(error.localizedDescription)"
                isLoading = false
            }
        }
    }

    private func loadArchivedPatients() async {
        let shouldLoad = await MainActor.run { () -> Bool in
            guard loggedInUser != nil else { return false }
            isLoading = true
            patientStatusMessage = "Carregando pacientes arquivados..."
            return true
        }

        guard shouldLoad else { return }

        do {
            let snapshot = try await database.collection("archivedPatients").getDocuments()
            let loadedArchivedPatients = snapshot.documents.compactMap(ArchivedPatient.init(document:))
            await MainActor.run {
                archivedPatients = loadedArchivedPatients
                patientStatusMessage = loadedArchivedPatients.isEmpty ? "Nenhum paciente arquivado." : ""
                isLoading = false
            }
        } catch {
            await MainActor.run {
                patientStatusMessage = "Erro ao carregar arquivados: \(error.localizedDescription)"
                isLoading = false
            }
        }
    }

    @MainActor
    private func savePatient() async {
        guard let user = loggedInUser else { return }

        let trimmedName = patientDraft.name.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !trimmedName.isEmpty else {
            patientStatusMessage = "Informe o nome do paciente."
            return
        }

        isLoading = true
        patientStatusMessage = "Salvando paciente..."

        let medications = Array(patientDraft.medications).sorted()
        let medicationStartDates = medications.reduce(into: [String: Timestamp]()) { partialResult, medication in
            partialResult[medication] = Timestamp(date: patientDraft.medicationStartDates[medication] ?? .now)
        }
        let now = Timestamp(date: .now)
        let createdAtTimestamp = Timestamp(date: patientDraft.createdAt)
        let selectedRoom = draftRoom
        let existingPatient = patientDraft.documentPath.flatMap { path in
            patients.first(where: { $0.documentPath == path })
        }
        let wasDeleted = existingPatient?.isDeleted ?? false
        let resolvedValue = patientDraft.isDeleted ? true : (existingPatient?.isResolved ?? false)
        var payload: [String: Any] = [
            "name": trimmedName,
            "gpa": patientDraft.gpa.trimmingCharacters(in: .whitespacesAndNewlines),
            "ig": patientDraft.ig.trimmingCharacters(in: .whitespacesAndNewlines),
            "hpp": patientDraft.hpp.trimmingCharacters(in: .whitespacesAndNewlines),
            "tv": patientDraft.tv.trimmingCharacters(in: .whitespacesAndNewlines),
            "others": patientDraft.others.trimmingCharacters(in: .whitespacesAndNewlines),
            "room": selectedRoom,
            "sector": patientDraft.sector,
            "isResolved": resolvedValue,
            "isDeleted": patientDraft.isDeleted,
            "medications": medications,
            "medicationStartDates": medicationStartDates,
            "updatedAt": now
        ]

        if patientDraft.isDeleted {
            payload["inactivatedAt"] = now
        } else if patientDraft.documentPath != nil {
            payload["inactivatedAt"] = FieldValue.delete()
        }

        do {
            let action: String
            let patientPath: String

            if let patientPath = patientDraft.documentPath {
                try await database.document(patientPath).setData(payload, merge: true)
                if patientDraft.isDeleted && !wasDeleted {
                    action = "Paciente inativado"
                } else if !patientDraft.isDeleted && wasDeleted {
                    action = "Paciente ativado"
                } else {
                    action = "Paciente editado"
                }
                try await appendHistory(
                    for: user,
                    patientPath: patientPath,
                    action: action,
                    summary: historySummary(
                        for: trimmedName,
                        gpa: patientDraft.gpa,
                        ig: patientDraft.ig,
                        room: selectedRoom,
                        sector: patientDraft.sector,
                        medications: medications,
                        isResolved: resolvedValue,
                        isDeleted: patientDraft.isDeleted
                    )
                )
                self.patientDraft.documentPath = patientPath
            } else {
                let document = try await patientCollection(for: user).addDocument(
                    data: payload.merging([
                        "createdAt": createdAtTimestamp,
                        "isResolved": false
                    ]) { current, _ in current }
                )
                patientPath = document.path
                action = patientDraft.isDeleted ? "Paciente criado como inativo" : "Paciente criado"
                try await appendHistory(
                    for: user,
                    patientPath: patientPath,
                    action: action,
                    summary: historySummary(
                        for: trimmedName,
                        gpa: patientDraft.gpa,
                        ig: patientDraft.ig,
                        room: selectedRoom,
                        sector: patientDraft.sector,
                        medications: medications,
                        isResolved: resolvedValue,
                        isDeleted: patientDraft.isDeleted
                    )
                )
            }

            loggedInScreen = patientDraft.isDeleted ? .resolvedHistory : .patients
            isPatientSheetPresented = false
            patientStatusMessage = "Paciente salvo com sucesso."
            isLoading = false
        } catch {
            patientStatusMessage = "Erro ao salvar paciente: \(error.localizedDescription)"
            isLoading = false
        }
    }

    @MainActor
    private func archiveHistoricalPatients() async {
        guard !resolvedHistoryPatients.isEmpty else { return }

        isLoading = true
        patientStatusMessage = "Arquivando pacientes..."

        do {
            let batch = database.batch()
            let archivedAt = Timestamp(date: .now)

            for patient in resolvedHistoryPatients {
                let archiveDocument = database.collection("archivedPatients").document()
                batch.setData([
                    "originalDocumentPath": patient.documentPath,
                    "name": patient.name,
                    "gpa": patient.gpa,
                    "ig": patient.ig,
                    "hpp": patient.hpp,
                    "tv": patient.tv,
                    "others": patient.others,
                    "room": patient.room,
                    "sector": patient.sector,
                    "medications": patient.medications,
                    "createdAt": patient.createdAt.map(Timestamp.init(date:)) as Any,
                    "updatedAt": patient.updatedAt.map(Timestamp.init(date:)) as Any,
                    "inactivatedAt": patient.inactivatedAt.map(Timestamp.init(date:)) as Any,
                    "archivedAt": archivedAt,
                    "isResolved": patient.isResolved,
                    "isDeleted": patient.isDeleted
                ].compactMapValues { $0 }, forDocument: archiveDocument)
                batch.deleteDocument(database.document(patient.documentPath))
            }

            try await batch.commit()
            patientStatusMessage = "Pacientes arquivados com sucesso."
            await loadArchivedPatients()
        } catch {
            patientStatusMessage = "Erro ao arquivar pacientes: \(error.localizedDescription)"
            isLoading = false
        }
    }

    @MainActor
    private func toggleResolved(for patient: Patient) async {
        await setResolved(!patient.isResolved, for: patient)
    }

    @MainActor
    private func setResolved(_ newValue: Bool, for patient: Patient) async {
        guard let user = loggedInUser else { return }

        isLoading = true
        patientStatusMessage = "Atualizando status..."

        do {
            try await database.document(patient.documentPath).setData([
                "isResolved": newValue,
                "updatedAt": Timestamp(date: .now)
            ], merge: true)
            try await appendHistory(
                for: user,
                patientPath: patient.documentPath,
                action: newValue ? "Paciente resolvido" : "Paciente reaberto",
                summary: historySummary(
                    for: patient.name,
                    gpa: patient.gpa,
                    ig: patient.ig,
                    room: patient.room,
                    sector: patient.sector,
                    medications: patient.medications,
                    isResolved: newValue,
                    isDeleted: patient.isDeleted
                )
            )

            patientStatusMessage = newValue ? "Paciente marcado como resolvido." : "Paciente reaberto."
            isLoading = false
        } catch {
            patientStatusMessage = "Erro ao atualizar paciente: \(error.localizedDescription)"
            isLoading = false
        }
    }

    private func existingResolvedValue(for patientPath: String) -> Bool {
        patients.first(where: { $0.documentPath == patientPath })?.isResolved ?? false
    }

    private func patientCollection(for user: LoggedInUser) -> CollectionReference {
        database.collection("users").document(user.id).collection("patients")
    }

    private func patientHistoryCollection(for patientPath: String) -> CollectionReference {
        database.document(patientPath).collection("history")
    }

    @MainActor
    private func loadPatientHistoryIfNeeded() async {
        guard patientDraft.id != nil, let patientPath = patientDraft.documentPath else {
            patientHistory = []
            patientHistoryStatus = "Sem historico."
            return
        }

        do {
            let snapshot = try await patientHistoryCollection(for: patientPath)
                .order(by: "timestamp", descending: true)
                .getDocuments()

            patientHistory = snapshot.documents.compactMap(PatientHistoryEntry.init(document:))
            patientHistoryStatus = patientHistory.isEmpty ? "Sem historico." : ""
        } catch {
            patientHistory = []
            patientHistoryStatus = "Erro ao carregar historico: \(error.localizedDescription)"
        }
    }

    private func appendHistory(for user: LoggedInUser, patientPath: String, action: String, summary: String) async throws {
        try await patientHistoryCollection(for: patientPath).addDocument(data: [
            "action": action,
            "editorName": user.name,
            "editorEmail": user.email,
            "summary": summary,
            "timestamp": Timestamp(date: .now)
        ])
    }

    private func historySummary(
        for name: String,
        gpa: String,
        ig: String,
        room: String,
        sector: String,
        medications: [String],
        isResolved: Bool,
        isDeleted: Bool
    ) -> String {
        let medicationText = medications.isEmpty ? "sem medicamentos" : medications.joined(separator: ", ")
        let resolvedText = isResolved ? "resolvido" : "pendente"
        let activityText = isDeleted ? "inativo" : "ativo"
        return "\(name) • GPA \(gpa) • IG \(ig) • Quarto \(room) • \(sector) • \(medicationText) • \(resolvedText) • \(activityText)"
    }

    private func formattedPatientCreationDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "pt_BR")
        formatter.dateFormat = "dd/MM/yy 'às' HH:mm'h'"
        return formatter.string(from: date)
    }

    private func requestNotificationPermissionIfNeeded() async {
        guard !notificationPermissionRequested else { return }

        notificationPermissionRequested = true

        do {
            _ = try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])
        } catch {
            print("Falha ao solicitar notificacoes: \(error.localizedDescription)")
        }
    }

    private func requestNotificationPermissionAfterInitialRender() async {
        do {
            try await Task.sleep(nanoseconds: 1_000_000_000)
        } catch {
            return
        }

        await requestNotificationPermissionIfNeeded()
    }

    private func startPatientsListener() {
        stopPatientsListener()

        patientsListener = database.collectionGroup("patients").addSnapshotListener { snapshot, error in
            if let error {
                Task { @MainActor in
                    patientStatusMessage = "Erro ao sincronizar pacientes: \(error.localizedDescription)"
                }
                return
            }

            guard let snapshot else { return }
            Task(priority: .utility) {
                let loadedPatients = snapshot.documents.compactMap(Patient.init(document:))
                await applyPatientUpdates(loadedPatients)
            }
        }
    }

    private func stopPatientsListener() {
        patientsListener?.remove()
        patientsListener = nil
    }

    @MainActor
    private func applyPatientUpdates(_ loadedPatients: [Patient]) async {
        let previousPatients = patients
        patients = loadedPatients
        patientStatusMessage = loadedPatients.isEmpty ? "Nenhum paciente cadastrado." : ""
        await synchronizeNotifications(from: previousPatients, to: loadedPatients)
    }

    @MainActor
    private func refreshNotificationsFromCurrentPatients() async {
        if notificationsMuted {
            stopAllNotifications()
            return
        }

        for patient in patients {
            await synchronizeNotifications(for: patient)
        }
    }

    @MainActor
    private func synchronizeNotifications(from previousPatients: [Patient], to currentPatients: [Patient]) async {
        guard !notificationsMuted else {
            stopAllNotifications()
            return
        }

        let previousByPath = Dictionary(uniqueKeysWithValues: previousPatients.map { ($0.documentPath, $0) })
        let currentByPath = Dictionary(uniqueKeysWithValues: currentPatients.map { ($0.documentPath, $0) })

        for patient in previousPatients where currentByPath[patient.documentPath] == nil {
            await cancelNotifications(for: patient)
        }

        for patient in currentPatients {
            guard let previousPatient = previousByPath[patient.documentPath] else {
                await synchronizeNotifications(for: patient)
                continue
            }

            guard notificationSignature(for: previousPatient) != notificationSignature(for: patient) else {
                continue
            }

            await synchronizeNotifications(for: patient, previousPatient: previousPatient)
        }
    }

    private func stopAllNotifications() {
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        center.removeAllDeliveredNotifications()
    }

    private func synchronizeNotifications(for patient: Patient) async {
        await synchronizeNotifications(for: patient, previousPatient: nil)
    }

    private func synchronizeNotifications(for patient: Patient, previousPatient: Patient?) async {
        guard !notificationsMuted else { return }

        if let previousPatient {
            await cancelNotifications(for: patient.id, medications: previousPatient.medications + patient.medications)
        } else {
            await cancelNotifications(for: patient)
        }

        guard !patient.isResolved, !patient.isDeleted else { return }

        for medication in patient.medications {
            let schedules = notificationSchedules(
                for: medication,
                referenceDate: patient.medicationStartDates[medication] ?? patient.createdAt ?? patient.updatedAt ?? .now
            )
            guard !schedules.isEmpty else { continue }

            let content = UNMutableNotificationContent()
            content.title = "Paciente \(patient.name)"
            content.body = "\(medication) • Quarto \(patient.room) • \(patient.sector)"
            content.sound = .default

            for (index, components) in schedules.enumerated() {
                let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
                let request = UNNotificationRequest(
                    identifier: notificationIdentifier(for: patient.id, medication: medication, slot: index),
                    content: content,
                    trigger: trigger
                )

                do {
                    try await UNUserNotificationCenter.current().add(request)
                } catch {
                    print("Falha ao agendar notificacao: \(error.localizedDescription)")
                }
            }
        }
    }

    private func cancelNotifications(for patient: Patient) async {
        await cancelNotifications(for: patient.id, medications: patient.medications)
    }

    private func cancelNotifications(for patientID: String, medications: [String]) async {
        let identifiers = Array(Set(medications)).flatMap { medication in
            notificationIdentifiers(for: patientID, medication: medication)
        }
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: identifiers)
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: identifiers)
    }

    private func notificationSignature(for patient: Patient) -> String {
        let medicationSignature = patient.medications.sorted().joined(separator: "|")
        let createdAtSignature = patient.createdAt?.formatted(date: .numeric, time: .standard) ?? "no-created-at"
        let medicationDatesSignature = patient.medications.sorted().map { medication in
            let dateText = patient.medicationStartDates[medication]?.formatted(date: .numeric, time: .standard) ?? "no-date"
            return "\(medication)=\(dateText)"
        }.joined(separator: "|")
        return [
            patient.name,
            patient.room,
            patient.sector,
            medicationSignature,
            medicationDatesSignature,
            createdAtSignature,
            patient.isResolved ? "resolved" : "pending",
            patient.isDeleted ? "deleted" : "active"
        ].joined(separator: "#")
    }

    @MainActor
    private func toggleNotificationsMuted() async {
        notificationsMuted.toggle()

        if notificationsMuted {
            stopAllNotifications()
            patientStatusMessage = "Notificacoes mutadas."
        } else {
            patientStatusMessage = "Notificacoes ativadas."
            await refreshNotificationsFromCurrentPatients()
        }
    }

    private func notificationIdentifiers(for patientID: String, medication: String) -> [String] {
        Array(0..<notificationSlotCount(for: medication)).map { slot in
            notificationIdentifier(for: patientID, medication: medication, slot: slot)
        }
    }

    private func notificationIdentifier(for patientID: String, medication: String, slot: Int) -> String {
        let sanitizedMedication = medication
            .replacingOccurrences(of: " ", with: "-")
            .replacingOccurrences(of: "/", with: "-")
        return "patient-\(patientID)-\(sanitizedMedication)-slot-\(slot)"
    }

    private func notificationSlotCount(for medication: String) -> Int {
        switch medication {
        case "Misoprostol 3/3horas":
            return 8
        case "Misoprostol 4/4horas":
            return 6
        case "BCF 1/1horas":
            return 1
        case "CTG 3/3horas":
            return 8
        case "teste 1/1minuto":
            return 1
        default:
            return 0
        }
    }

    private func notificationSchedules(for medication: String, referenceDate: Date) -> [DateComponents] {
        let calendar = Calendar.current

        switch medication {
        case "Misoprostol 3/3horas", "CTG 3/3horas":
            return repeatingHourSchedules(every: 3, referenceDate: referenceDate, calendar: calendar)
        case "Misoprostol 4/4horas":
            return repeatingHourSchedules(every: 4, referenceDate: referenceDate, calendar: calendar)
        case "BCF 1/1horas":
            let components = calendar.dateComponents([.minute, .second], from: referenceDate)
            return [DateComponents(minute: components.minute, second: components.second)]
        case "teste 1/1minuto":
            let components = calendar.dateComponents([.second], from: referenceDate)
            return [DateComponents(second: components.second)]
        default:
            return []
        }
    }

    private func repeatingHourSchedules(every intervalHours: Int, referenceDate: Date, calendar: Calendar) -> [DateComponents] {
        guard let firstAlertDate = calendar.date(byAdding: .hour, value: intervalHours, to: referenceDate) else {
            return []
        }

        let firstComponents = calendar.dateComponents([.hour, .minute, .second], from: firstAlertDate)
        let startHour = firstComponents.hour ?? 0
        let minute = firstComponents.minute
        let second = firstComponents.second

        return stride(from: startHour, to: startHour + 24, by: intervalHours).map { rawHour in
            DateComponents(hour: rawHour % 24, minute: minute, second: second)
        }
    }
}

#Preview {
    ContentView()
}
