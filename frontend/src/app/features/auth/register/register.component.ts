import { Component, inject, signal } from '@angular/core';
import { FormBuilder, ReactiveFormsModule, Validators } from '@angular/forms';
import { Router, RouterLink } from '@angular/router';
import { HttpErrorResponse } from '@angular/common/http';
import { AuthService } from '../../../core/services/auth.service';

const PASSWORD_PATTERN = /^\S{8,64}$/;

@Component({
  selector: 'app-register',
  standalone: true,
  imports: [ReactiveFormsModule, RouterLink],
  template: `
    <div class="auth-wrapper">
      <form [formGroup]="form" (ngSubmit)="onSubmit()" class="auth-card">
        <h2>Create account</h2>
        <p class="subtitle">Register a new user account</p>

        @if (errorMessage()) {
          <div class="error-banner">{{ errorMessage() }}</div>
        }

        <div class="field">
          <label for="name">Name</label>
          <input id="name" type="text" formControlName="name" placeholder="Your name" />
        </div>

        <div class="field">
          <label for="email">Email</label>
          <input id="email" type="email" formControlName="email" placeholder="user@example.com" />
        </div>

        <div class="field">
          <label for="password">Password</label>
          <input id="password" type="password" formControlName="password" placeholder="8–64 characters, no spaces" />
          @if (form.controls.password.touched && form.controls.password.invalid) {
            <small class="hint">Password must be 8–64 characters with no spaces.</small>
          }
        </div>

        <button type="submit" [disabled]="form.invalid || isLoading()">
          {{ isLoading() ? 'Creating account...' : 'Register' }}
        </button>

        <div class="footer-links">
          <span>Already have an account? <a routerLink="/login">Sign in</a></span>
          <a routerLink="/">Continue as Guest</a>
        </div>
      </form>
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
    button {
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
    button:disabled { opacity: 0.55; cursor: not-allowed; }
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
export class RegisterComponent {
  private readonly fb = inject(FormBuilder);
  private readonly authService = inject(AuthService);
  private readonly router = inject(Router);

  readonly isLoading = signal(false);
  readonly errorMessage = signal<string | null>(null);

  readonly form = this.fb.nonNullable.group({
    name: ['', [Validators.required, Validators.minLength(2)]],
    email: ['', [Validators.required, Validators.email]],
    password: ['', [Validators.required, Validators.pattern(PASSWORD_PATTERN)]]
  });

  onSubmit(): void {
    if (this.form.invalid || this.isLoading()) return;

    this.isLoading.set(true);
    this.errorMessage.set(null);

    this.authService.register(this.form.getRawValue()).subscribe({
      next: () => {
        this.isLoading.set(false);
        this.router.navigate(['/']);
      },
      error: (err: HttpErrorResponse) => {
        this.isLoading.set(false);
        this.errorMessage.set(err.error?.message || 'Registration failed.');
      }
    });
  }
}