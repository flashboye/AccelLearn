// app/premium/page.tsx
'use client'
import { useEffect, useState } from 'react'
import { useRouter } from 'next/navigation'
import { useAuth } from '@/lib/auth-context'
import { useToast } from '@/lib/toast-context'
import { createClient } from '@/lib/supabase/client'
import styles from './premium.module.css'

declare global {
  interface Window {
    PaystackPop: {
      setup: (config: Record<string, unknown>) => { openIframe: () => void }
    }
  }
}

export default function PremiumPage() {
  const { user, profile, loading: authLoading, refreshProfile } = useAuth()
  const toast = useToast()
  const router = useRouter()
  const supabase = createClient()

  const [price, setPrice] = useState(1500)
  const [priceLabel, setPriceLabel] = useState('₦1,500')
  const [processing, setProcessing] = useState(false)
  const [verifying, setVerifying] = useState(false)

  // Fetch dynamic pricing from app_settings
  useEffect(() => {
    supabase
      .from('app_settings')
      .select('setting_value')
      .eq('setting_key', 'premium_price')
      .maybeSingle()
      .then(({ data }) => {
        if (data?.setting_value) {
          const num = parseFloat(data.setting_value)
          if (!isNaN(num)) {
            setPrice(num)
            setPriceLabel(`₦${num.toLocaleString('en-NG', { minimumFractionDigits: 2 })}`)
          }
        }
      })
  // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [])

  const isPremium = profile?.is_premium
  const premiumExpiry = profile?.premium_expires_at
    ? new Date(profile.premium_expires_at).toLocaleDateString('en-NG', {
        day: 'numeric', month: 'long', year: 'numeric',
      })
    : null

  const handleSubscribe = async () => {
    if (!user) {
      router.push('/login?redirect=/premium')
      return
    }

    if (!window.PaystackPop) {
      toast.info('Payment system is loading. Please wait a moment and try again.')
      return
    }

    setProcessing(true)

    try {
      // Initialize payment via edge function
      const { data, error } = await supabase.functions.invoke('paystack_premium', {
        body: { action: 'initialize' },
      })

      if (error || !data) {
        toast.error('Failed to initialize payment. Please try again.')
        setProcessing(false)
        return
      }

      const { reference } = data

      if (!reference) {
        toast.error('Invalid payment response. Please try again.')
        setProcessing(false)
        return
      }

      // Open Paystack popup
      const handler = window.PaystackPop.setup({
        key: process.env.NEXT_PUBLIC_PAYSTACK_PUBLIC_KEY,
        email: user.email,
        amount: price * 100, // Paystack uses kobo
        currency: 'NGN',
        ref: reference,
        callback: async (response: { reference: string }) => {
          // Payment was successful — verify
          setVerifying(true)
          await verifyPayment(response.reference)
        },
        onClose: () => {
          setProcessing(false)
        },
      })
      handler.openIframe()
    } catch (err) {
      console.error('Payment error:', err)
      toast.error('Something went wrong. Please try again.')
      setProcessing(false)
    }
  }

  const verifyPayment = async (reference: string) => {
    try {
      for (let attempt = 0; attempt < 5; attempt++) {
        const { data } = await supabase.functions.invoke('paystack_premium', {
          body: { action: 'verify', reference },
        })

        if (data?.paid || data?.status === 'success') {
          await refreshProfile()
          setVerifying(false)
          setProcessing(false)
          toast.success('🎉 Premium activated! Enjoy your subscription.')
          return
        }

        await new Promise((r) => setTimeout(r, 1500))
      }

      toast.warning('Payment detected but not yet confirmed. It may take a few minutes for your premium to activate.')
    } catch {
      toast.warning('Verification failed. If you paid, your subscription will be activated shortly.')
    } finally {
      setVerifying(false)
      setProcessing(false)
    }
  }

  const features = [
    { text: 'Model answers for all theory questions' },
    { text: 'MCQ correct answers highlighted' },
    { text: 'Detailed explanations & marking guides' },
    { text: 'Answer PDF downloads' },
    { text: 'Quiz mode with live scoring' },
    { text: 'Ad-free experience everywhere' },
    { text: 'Priority support access' },
    { text: 'Early access to new features' },
  ]

  return (
    <div className={styles.page}>
      <div className={styles.inner}>
        <div className={styles.header}>
          <h1>
            Unlock <span className="gradient-text-gold">Premium</span>
          </h1>
          <p className="subtitle">
            Get the full AccelLearn experience with model answers, explanations, and exclusive features.
          </p>
        </div>

        <div className={styles.pricingCard}>
          <div style={{ textAlign: 'center' }}>
            <div className={styles.planName}>★ AccelLearn Premium</div>

            <div className={styles.price}>
              <span className={styles.priceAmount}>{priceLabel}</span>
              <span className={styles.pricePeriod}>/ month</span>
            </div>
          </div>

          <div className={styles.featuresGrid}>
            {features.map((f, i) => (
              <div key={i} className={styles.featureItem}>
                <span className={styles.featureCheck}>✓</span>
                <span>{f.text}</span>
              </div>
            ))}
          </div>

          {isPremium ? (
            <div className={styles.activeStatus}>
              <div className={styles.activeIcon}>✅</div>
              <h3 style={{ fontWeight: 700, fontSize: 18, marginBottom: 8 }}>
                Premium is Active!
              </h3>
              <p style={{ color: 'var(--text-secondary)', fontSize: 14 }}>
                {premiumExpiry
                  ? `Your subscription is active until ${premiumExpiry}.`
                  : 'Your subscription is currently active.'}
              </p>
              <button
                className="btn btn-gold"
                style={{ marginTop: 20 }}
                onClick={handleSubscribe}
                disabled={processing}
              >
                {processing ? <span className="spinner" /> : 'Renew Early'}
              </button>
            </div>
          ) : (
            <div className={styles.ctaSection}>
              <button
                className="btn btn-gold btn-lg btn-full"
                onClick={handleSubscribe}
                disabled={processing || verifying || authLoading}
              >
                {verifying ? (
                  <>
                    <span className="spinner" /> Verifying payment...
                  </>
                ) : processing ? (
                  <>
                    <span className="spinner" /> Processing...
                  </>
                ) : (
                  `Subscribe for ${priceLabel}/month`
                )}
              </button>
              <div className={styles.securityNote}>
                🔒 Secured by Paystack. Your card details are never stored.
              </div>
            </div>
          )}
        </div>
      </div>
    </div>
  )
}
