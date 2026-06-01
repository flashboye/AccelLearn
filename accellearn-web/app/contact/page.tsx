// app/contact/page.tsx
'use client'
import { useState } from 'react'
import styles from './contact.module.css'

export default function ContactPage() {
  const [form, setForm] = useState({ name: '', email: '', message: '' })
  const [sent, setSent] = useState(false)

  const handleSubmit = (e: React.FormEvent) => {
    e.preventDefault()
    // Open mailto link as a simple contact method
    const subject = encodeURIComponent(`Contact from ${form.name}`)
    const body = encodeURIComponent(`Name: ${form.name}\nEmail: ${form.email}\n\n${form.message}`)
    window.location.href = `mailto:support@accellearn.com?subject=${subject}&body=${body}`
    setSent(true)
  }

  return (
    <section className={styles.contactSection}>
      <div className={styles.container}>
        <div className={styles.header}>
          <h1 className={styles.title}>Get in Touch</h1>
          <p className={styles.subtitle}>
            Have questions, feedback, or need help? We&apos;d love to hear from you.
          </p>
        </div>

        <div className={styles.grid}>
          {/* Contact Info */}
          <div className={styles.infoCard}>
            <div className={styles.infoItem}>
              <div className={styles.infoIcon}>📧</div>
              <div>
                <div className={styles.infoLabel}>Email</div>
                <a href="mailto:support@accellearn.com" className={styles.infoValue}>
                  support@accellearn.com
                </a>
              </div>
            </div>
            <div className={styles.infoItem}>
              <div className={styles.infoIcon}>📱</div>
              <div>
                <div className={styles.infoLabel}>Social Media</div>
                <div className={styles.infoValue}>@accellearn on all platforms</div>
              </div>
            </div>
            <div className={styles.infoItem}>
              <div className={styles.infoIcon}>⏰</div>
              <div>
                <div className={styles.infoLabel}>Response Time</div>
                <div className={styles.infoValue}>Within 24 hours</div>
              </div>
            </div>
          </div>

          {/* Contact Form */}
          <form className={styles.form} onSubmit={handleSubmit}>
            {sent && (
              <div className={styles.successBanner}>
                ✅ Your email client should open. If not, email us directly at support@accellearn.com
              </div>
            )}
            <div className="input-group">
              <label htmlFor="contact-name">Name</label>
              <input
                id="contact-name"
                className="input"
                type="text"
                placeholder="Your full name"
                value={form.name}
                onChange={(e) => setForm({ ...form, name: e.target.value })}
                required
              />
            </div>
            <div className="input-group">
              <label htmlFor="contact-email">Email</label>
              <input
                id="contact-email"
                className="input"
                type="email"
                placeholder="your@email.com"
                value={form.email}
                onChange={(e) => setForm({ ...form, email: e.target.value })}
                required
              />
            </div>
            <div className="input-group">
              <label htmlFor="contact-message">Message</label>
              <textarea
                id="contact-message"
                className={`input ${styles.textarea}`}
                placeholder="How can we help you?"
                rows={5}
                value={form.message}
                onChange={(e) => setForm({ ...form, message: e.target.value })}
                required
              />
            </div>
            <button type="submit" className={styles.submitBtn}>
              Send Message
            </button>
          </form>
        </div>
      </div>
    </section>
  )
}
