//
//  AuthFormView.swift
//  testemedapp
//
//  Created by OpenAI Codex.
//

import SwiftUI

struct AuthFormView: View {
    @Binding var mode: ContentView.ScreenMode
    @Binding var name: String
    @Binding var email: String
    @Binding var password: String

    let isLoading: Bool
    let statusMessage: String
    let primaryTextColor: Color
    let secondaryTextColor: Color
    let accentPink: Color
    let softPink: Color
    let isActionDisabled: Bool
    let onSubmit: () -> Void

    var body: some View {
        GeometryReader { geometry in
            ScrollView {
                VStack {
                    Spacer(minLength: 40)

                    VStack(spacing: 26) {
                        VStack(spacing: 10) {
                            Text("GOHelp")
                                .font(.system(size: 34, weight: .bold, design: .rounded))
                                .foregroundStyle(primaryTextColor)

                            Text(mode == .login ? "Entre para visualizar e acompanhar os pacientes." : "Crie sua conta para acessar o acompanhamento.")
                                .font(.footnote)
                                .foregroundStyle(secondaryTextColor)
                                .multilineTextAlignment(.center)
                        }

                        HStack(spacing: 6) {
                            authModeButton(.login)
                            authModeButton(.register)
                        }
                        .padding(6)
                        .background(softPink.opacity(0.6))
                        .clipShape(Capsule())

                        VStack(spacing: 14) {
                            if mode == .register {
                                TextField("Nome", text: $name)
                                    .textFieldStyle(.roundedBorder)
                                    .padding(.horizontal, 2)
                            }

                            TextField("Email", text: $email)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .keyboardType(.emailAddress)
                                .textFieldStyle(.roundedBorder)
                                .padding(.horizontal, 2)

                            SecureField("Senha", text: $password)
                                .textFieldStyle(.roundedBorder)
                                .padding(.horizontal, 2)
                        }

                        Button(action: onSubmit) {
                            Text(mode == .login ? "Entrar" : "Cadastrar")
                                .font(.headline.weight(.semibold))
                                .foregroundStyle(Color.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .background(authActionButtonBackground)
                                .clipShape(RoundedRectangle(cornerRadius: 16))
                                .contentShape(RoundedRectangle(cornerRadius: 16))
                        }
                        .buttonStyle(.plain)
                        .disabled(isActionDisabled)

                        if isLoading {
                            ProgressView("Processando...")
                                .tint(accentPink)
                        }

                        Text(statusMessage)
                            .font(.footnote)
                            .foregroundStyle(secondaryTextColor)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: 360)

                    Spacer()
                }
                .frame(minHeight: geometry.size.height)
                .padding()
            }
            .scrollIndicators(.hidden)
        }
        .background(Color.white.opacity(0.72))
        .clipShape(RoundedRectangle(cornerRadius: 24))
        .overlay(
            RoundedRectangle(cornerRadius: 24)
                .stroke(softPink.opacity(0.8), lineWidth: 1)
        )
    }

    private func authModeButton(_ screenMode: ContentView.ScreenMode) -> some View {
        Button {
            mode = screenMode
        } label: {
            Text(screenMode.rawValue)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(mode == screenMode ? Color.white : primaryTextColor)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(mode == screenMode ? accentPink : softPink)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private var authActionButtonBackground: Color {
        if isActionDisabled {
            return softPink
        }

        return Color(red: 0.73, green: 0.16, blue: 0.41)
    }
}
