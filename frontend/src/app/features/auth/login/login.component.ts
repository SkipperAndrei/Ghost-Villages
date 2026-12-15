import { Component, inject, signal } from '@angular/core';
import { FormBuilder, ReactiveFormsModule, Validators } from '@angular/forms';
import { Router, RouterLink } from '@angular/router';
import { HttpErrorResponse } from '@angular/common/http';
import { AuthService } from '../../../core/services/auth.service';

const PASSWORD_PATTERN = /^\S{8,64}$/;

@Component({
  selector: 'app-login',
  standalone: true,
  imports: [ReactiveFormsModule, RouterLink],
  template: `
    <div class="auth-wrapper">
      <div class="auth-card">
        <h2>Sign in</h2>
        <p class="subtitle">
          @if (step() === 1) {
            Enter your email address to continue
          } @else {
            Enter your password for <strong>{{ emailControl.value }}</strong>
          }
        </p>

        @if (errorMessage()) {
          <div class="error-banner">{{ errorMessage() }}</div>
        }

        @if (step() === 1) {
          <form [formGroup]="emailForm" (ngSubmit)="onContinueEmail()">
            <div class="field">
              <label for="email">Email</label>
              <input id="email" type="email" formControlName="email" placeholder="admin@example.com" />
            </div>

            <button type="submit" [disabled]="emailForm.invalid || isLoading()">
              {{ isLoading() ? 'Checking...' : 'Continue' }}
            </button>
          </form>
        } @else {
          <form [formGroup]="passwordForm" (ngSubmit)="onSubmitLogin()">
            <div class="email-pill">
              <span>{{ emailControl.value }}</span>
              <button type="button" class="link-btn" (click)="backToEmail()">Change</button>
            </div>

            <div class="field">
              <label for="password">Password</label>
              <input id="password" type="password" formControlName="password" placeholder="8–64 characters, no spaces" />
              @if (passwordForm.controls.password.touched && passwordForm.controls.password.invalid) {
                <small class="hint">Password must be 8–64 characters with no spaces.</small>
              }
            </div>

            <button type="submit" [disabled]="passwordForm.invalid || isLoading()">
              {{ isLoading() ? 'Signing in...' : 'Sign in' }}
            </button>
          </form>
        }

        <div class="footer-links">
          <span>Don't have an account? <a routerLink="/register">Create account</a></span>
          <a routerLink="/">Continue as Guest</a>
        </div>
      </div>
    </div>
  `,
  styles: [`
    .auth-wrapper {
      min-height: 100vh;
      display: grid;
      place-items: center;
      background: #0f172a;
      font-family: system-ui, -apple-system, sans-serif;
    }
    .auth-card {
      width: 100%;
      max-width: 400px;
      padding: 2rem;
      background: #1e293b;
      color: #f8fafc;
      border-radius: 12px;
      box-shadow: 0 10px 25px rgba(0, 0, 0, 0.35);
    }
    h2 { margin: 0 0 0.25rem; font-size: 1.5rem; }
    .subtitle { margin: 0 0 1.5rem; color: #94a3b8; font-size: 0.9rem; }
    .field { display: flex; flex-direction: column; gap: 0.4rem; margin-bottom: 1rem; }
    label { font-size: 0.85rem; color: #cbd5e1; }
    input {
      padding: 0.65rem 0.8rem;
      border-radius: 8px;
      border: 1px solid #334155;
      background: #0f172a;
      color: #f8fafc;
      font-size: 0.95rem;
    }
    input:focus { outline: 2px solid #3b82f6; border-color: transparent; }
    button[type="submit"] {
      width: 100%;
      margin-top: 0.5rem;
      padding: 0.75rem;
      border: none;
      border-radius: 8px;
      background: #3b82f6;
      color: white;
      font-weight: 600;
      cursor: pointer;
    }
    button[type="submit"]:disabled { opacity: 0.55; cursor: not-allowed; }
    .email-pill {
      display: flex;
      justify-content: space-between;
      align-items: center;
      padding: 0.5rem 0.75rem;
      margin-bottom: 1rem;
      border-radius: 8px;
      background: #0f172a;
      border: 1px solid #334155;
      font-size: 0.88rem;
    }
    .link-btn {
      background: none;
      border: none;
      color: #60a5fa;
      cursor: pointer;
      font-size: 0.85rem;
      padding: 0;
    }
    .hint { color: #f87171; font-size: 0.78rem; }
    .error-banner {
      padding: 0.65rem 0.8rem;
      margin-bottom: 1rem;
      border-radius: 8px;
      background: rgba(239, 68, 68, 0.15);
      border: 1px solid #ef4444;
      color: #fca5a5;
      font-size: 0.85rem;
    }
    .footer-links {
      margin-top: 1.25rem;
      display: flex;
      flex-direction: column;
      gap: 0.5rem;
      text-align: center;
      font-size: 0.85rem;
      color: #94a3b8;
    }
    .footer-links a { color: #60a5fa; text-decoration: none; }
  `]
})
export class LoginComponent {
  private readonly fb = inject(FormBuilder);
  private readonly authService = inject(AuthService);
  private readonly router = inject(Router);

  readonly step = signal<1 | 2>(1);
  readonly isLoading = signal(false);
  readonly errorMessage = signal<string | null>(null);

  readonly emailForm = this.fb.nonNullable.group({
    email: ['', [Validators.required, Validators.email]]
  });

  readonly passwordForm = this.fb.nonNullable.group({
    password: ['', [Validators.required, Validators.pattern(PASSWORD_PATTERN)]]
  });

  get emailControl() {
    return this.emailForm.controls.email;
  }

  onContinueEmail(): void {
    if (this.emailForm.invalid || this.isLoading()) return;

    this.isLoading.set(true);
    this.errorMessage.set(null);

    this.authService.checkEmail(this.emailControl.value.trim()).subscribe({
      next: () => {
        this.isLoading.set(false);
        this.step.set(2);
      },
      error: (err: HttpErrorResponse) => {
        this.isLoading.set(false);
        this.errorMessage.set(err.error?.message || 'Please enter a valid email address.');
      }
    });
  }

  backToEmail(): void {
    this.passwordForm.reset();
    this.errorMessage.set(null);
    this.step.set(1);
  }

  onSubmitLogin(): void {
    if (this.passwordForm.invalid || this.isLoading()) return;

    this.isLoading.set(true);
    this.errorMessage.set(null);

    this.authService.login({
      email: this.emailControl.value.trim(),
      password: this.passwordForm.controls.password.value
    }).subscribe({
      next: () => {
        this.isLoading.set(false);
        this.router.navigate(['/']);
      },
      error: (err: HttpErrorResponse) => {
        this.isLoading.set(false);
        this.errorMessage.set(err.error?.message || 'Invalid email or password.');
      }
    });
  }
}