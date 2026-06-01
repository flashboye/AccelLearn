// app/layout.tsx
import type { Metadata } from 'next'
import Script from 'next/script'
import './globals.css'
import { AuthProvider } from '@/lib/auth-context'
import { ToastProvider } from '@/lib/toast-context'
import Navbar from '@/components/Navbar'
import Footer from '@/components/Footer'

export const metadata: Metadata = {
  title: 'AccelLearn — Your Past Questions, Structured',
  description:
    'Access structured past questions, courses, and projects for Nigerian universities. Subscribe to Premium for model answers, explanations, and quiz mode.',
  keywords: ['past questions', 'university', 'Nigeria', 'exam prep', 'UNICAL', 'UNICROSS', 'AccelLearn'],
  openGraph: {
    title: 'AccelLearn — Your Past Questions, Structured',
    description: 'The smarter way to prepare for Nigerian university exams.',
    type: 'website',
  },
}

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="en" data-theme="dark">
      <body>
        <AuthProvider>
          <ToastProvider>
            <Navbar />
            <main style={{ minHeight: 'calc(100vh - 64px)' }}>{children}</main>
            <Footer />
          </ToastProvider>
        </AuthProvider>

        {/* Paystack Inline JS — loaded once globally via next/script */}
        <Script
          src="https://js.paystack.co/v1/inline.js"
          strategy="lazyOnload"
        />
      </body>
    </html>
  )
}
