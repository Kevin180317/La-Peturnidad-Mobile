import { type ServiceResult } from "@/types";
import { supabase } from "@/utils/supabase";

export const EMAIL_CONFIRMATION_REDIRECT_URL = "https://luckytracker.com.mx/email-confirmed";

type AuthErrorLike = { code?: string; status?: number; message?: string } | null | undefined;

const RATE_LIMIT_CODES = new Set([
  "over_email_send_rate_limit",
  "over_request_rate_limit",
  "over_sms_send_rate_limit",
]);

export const PASSWORD_MIN_LENGTH = 8;

export const PASSWORD_HINT = `Mínimo ${PASSWORD_MIN_LENGTH} caracteres, con letras, números y un símbolo (!, #, $...). Sin repetir el mismo carácter 3 veces seguidas`;

// Free tier sin "leaked password protection": las reglas se validan en el cliente
export function passwordError(password: string): string | null {
  if (password.length < PASSWORD_MIN_LENGTH) {
    return `La contraseña debe tener al menos ${PASSWORD_MIN_LENGTH} caracteres`;
  }
  if (!/[A-Za-z]/.test(password) || !/\d/.test(password)) {
    return "La contraseña debe incluir letras y números";
  }
  if (!/[^A-Za-z0-9]/.test(password)) {
    return "La contraseña debe incluir al menos un símbolo (!, #, $...)";
  }
  if (/(.)\1\1/.test(password)) {
    return "No repitas el mismo carácter 3 veces seguidas";
  }
  return null;
}

export function emailError(email: string): string | null {
  return /^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/.test(email.trim()) ? null : "Escribe un correo válido (ejemplo@correo.com)";
}

export const GENERIC_AUTH_ERROR = "Ocurrió un error. Intenta de nuevo más tarde";

export function isRateLimitError(error: AuthErrorLike): boolean {
  return !!error && (RATE_LIMIT_CODES.has(error.code ?? "") || error.status === 429);
}

// Traduce los códigos de error de Supabase Auth a mensajes en español para el usuario
export function authErrorMessage(error: AuthErrorLike): string {
  if (isRateLimitError(error)) return "Demasiados intentos, espera un momento";
  switch (error?.code) {
    case "invalid_credentials":
      return "Correo o contraseña incorrectos";
    case "email_not_confirmed":
      return "Confirma tu correo electrónico para continuar";
    case "user_already_exists":
    case "email_exists":
      return "Este correo ya está registrado";
    case "otp_expired":
      return "El código expiró o no es válido";
    case "same_password":
      return "La nueva contraseña debe ser distinta a la anterior";
    case "weak_password":
      return "La contraseña es demasiado débil";
    case "email_address_invalid":
    case "validation_failed":
      return "Revisa que el correo electrónico sea válido";
    default:
      return GENERIC_AUTH_ERROR;
  }
}

class AuthService {
  async signOut(): Promise<ServiceResult> {
    try {
      const { error } = await supabase.auth.signOut({ scope: "local" });
      if (error) throw error;
      return { success: true };
    } catch (error: any) {
      return { success: false, error: error.message };
    }
  }

  // Borra cuenta, datos y archivos del usuario (edge function delete-account) y cierra la sesión local
  async deleteAccount(): Promise<ServiceResult> {
    try {
      const { error } = await supabase.functions.invoke("delete-account", { method: "POST" });
      if (error) throw error;
      await supabase.auth.signOut({ scope: "local" });
      return { success: true };
    } catch (error: any) {
      return { success: false, error: error.message };
    }
  }

  async signIn(email: string, password: string) {
    return supabase.auth.signInWithPassword({ email: email.trim(), password: password.trim() });
  }

  // Solo se llama después de marcar el checkbox de Términos y Privacidad: la fecha viaja en
  // user_metadata y register-extended la copia a user_profiles.terms_accepted_at.
  async signUp(email: string, password: string) {
    return supabase.auth.signUp({
      email: email.trim(),
      password: password.trim(),
      options: {
        emailRedirectTo: EMAIL_CONFIRMATION_REDIRECT_URL,
        data: { terms_accepted_at: new Date().toISOString() },
      },
    });
  }

  async resendConfirmation(email: string) {
    return supabase.auth.resend({
      type: "signup",
      email: email.trim(),
      options: { emailRedirectTo: EMAIL_CONFIRMATION_REDIRECT_URL },
    });
  }

  async sendOtp(email: string) {
    return supabase.auth.signInWithOtp({
      email: email.trim(),
      options: { shouldCreateUser: false },
    });
  }

  async verifyOtp(email: string, token: string) {
    return supabase.auth.verifyOtp({
      email: email.trim(),
      token,
      type: "email",
    });
  }

  // Envía un enlace de confirmación al correo nuevo; el correo actual sigue vigente hasta confirmarlo
  async changeEmail(email: string) {
    return supabase.auth.updateUser({ email: email.trim() }, { emailRedirectTo: EMAIL_CONFIRMATION_REDIRECT_URL });
  }

  async updatePassword(password: string) {
    return supabase.auth.updateUser({ password: password.trim() });
  }
}

export const authService = new AuthService();
