import Link from 'next/link'
import Image from 'next/image'
import styles from './Footer.module.css'

export default function Footer() {
  return (
    <footer className={styles.footer}>
      <div className={styles.inner}>
        <div className={styles.grid}>
          {/* Column 1: Logo & Info */}
          <div className={styles.col}>
            <Link href="/" className={styles.logo}>
              <Image src="/logo.png" alt="AccelLearn" width={28} height={28} className={styles.logoImg} />
              <span>AccelLearn</span>
            </Link>
            <p className={styles.desc}>
              Your go-to platform for past questions, courses, projects and exam success.
            </p>
            <div className={styles.socials}>
              {/* Facebook */}
              <a href="#" className={styles.socialIcon} aria-label="Facebook">
                <svg width="18" height="18" fill="currentColor" viewBox="0 0 24 24">
                  <path d="M18 2h-3a5 5 0 00-5 5v3H7v4h3v8h4v-8h3l1-4h-4V7a1 1 0 011-1h3z"></path>
                </svg>
              </a>
              {/* Twitter */}
              <a href="#" className={styles.socialIcon} aria-label="Twitter">
                <svg width="18" height="18" fill="currentColor" viewBox="0 0 24 24">
                  <path d="M23 3a10.9 10.9 0 01-3.14 1.53 4.48 4.48 0 00-7.86 3v1A10.66 10.66 0 013 4s-4 9 5 13a11.64 11.64 0 01-7 2c9 5 20 0 20-11.5a4.5 4.5 0 00-.08-.83A7.72 7.72 0 0023 3z"></path>
                </svg>
              </a>
              {/* Instagram */}
              <a href="#" className={styles.socialIcon} aria-label="Instagram">
                <svg width="18" height="18" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" viewBox="0 0 24 24">
                  <rect x="2" y="2" width="20" height="20" rx="5" ry="5"></rect>
                  <path d="M16 11.37A4 4 0 1112.63 8 4 4 0 0116 11.37z"></path>
                  <line x1="17.5" y1="6.5" x2="17.51" y2="6.5"></line>
                </svg>
              </a>
              {/* Email/Mail */}
              <a href="#" className={styles.socialIcon} aria-label="Email">
                <svg width="18" height="18" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" viewBox="0 0 24 24">
                  <path d="M4 4h16c1.1 0 2 .9 2 2v12c0 1.1-.9 2-2 2H4c-1.1 0-2-.9-2-2V6c0-1.1.9-2 2-2z"></path>
                  <polyline points="22,6 12,13 2,6"></polyline>
                </svg>
              </a>
            </div>
          </div>

          {/* Column 2: Quick Links */}
          <div className={styles.col}>
            <h4 className={styles.colTitle}>Quick Links</h4>
            <Link href="/premium" className={styles.link}>Premium</Link>
            <Link href="/courses" className={styles.link}>Courses</Link>
            <Link href="/projects" className={styles.link}>Projects</Link>
            <Link href="/download" className={styles.link}>Download</Link>
          </div>

          {/* Column 3: Company */}
          <div className={styles.col}>
            <h4 className={styles.colTitle}>Company</h4>
            <Link href="/#about" className={styles.link}>About Us</Link>
            <Link href="/contact" className={styles.link}>Contact Us</Link>
            <Link href="/privacy" className={styles.link}>Privacy Policy</Link>
            <Link href="/terms" className={styles.link}>Terms of Use</Link>
          </div>

          {/* Column 4: Newsletter */}
          <div className={styles.col}>
            <h4 className={styles.colTitle}>Stay Updated</h4>
            <p className={styles.desc}>
              Subscribe to get important updates and offers.
            </p>
            <form className={styles.newsletter}>
              <input type="email" placeholder="Enter your email" className={styles.input} required />
              <button type="submit" className={styles.subscribeBtn}>Subscribe</button>
            </form>
          </div>
        </div>

        <div className={styles.bottomBar}>
          <p>© 2024 AccelLearn. All rights reserved.</p>
          <p>Made with ❤️ for students</p>
        </div>
      </div>
    </footer>
  )
}
