// app/page.tsx — Landing Page (redesigned to match prototype)
'use client'
import { useState, useEffect } from 'react'
import Image from 'next/image'
import Link from 'next/link'
import styles from './page.module.css'

export default function HomePage() {
  const [currentSlide, setCurrentSlide] = useState(0)
  const heroSlides = ['/hero-mockup-new.png', '/student-mockup-2.png']

  useEffect(() => {
    const timer = setInterval(() => {
        setCurrentSlide((prev) => (prev === heroSlides.length - 1 ? 0 : prev + 1))
    }, 5000)
    return () => clearInterval(timer)
  }, [heroSlides.length])

  const goToSlide = (index: number) => {
    setCurrentSlide(index)
  }

  const featureCards = [
    {
      title: 'Premium',
      description: 'Unlock all features and access exclusive content.',
      linkTitle: 'View Plans',
      linkHref: '/premium',
      iconContainerStyle: { background: '#6d28d9' }, // purple color for premium icon
      icon: (
        <svg width="24" height="24" fill="none" viewBox="0 0 24 24" stroke="white" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round">
          <path d="M2 22h20M2 11l4-7 4 7 2-3 2 3 4-7 4 7v11H2z" />
        </svg>
      ),
      linkColor: '#c084fc',
    },
    {
      title: 'Courses',
      description: 'Browse structured courses and study materials.',
      linkTitle: 'Browse Courses',
      linkHref: '/courses',
      iconContainerStyle: { background: '#2563eb' }, // blue color for courses icon
      icon: (
        <svg width="24" height="24" fill="none" viewBox="0 0 24 24" stroke="white" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round">
          <path d="M4 19.5v-15A2.5 2.5 0 0 1 6.5 2H20v20H6.5a2.5 2.5 0 0 1 0-5H20" />
        </svg>
      ),
      linkColor: '#60a5fa',
    },
    {
      title: 'Projects',
      description: 'Explore real world projects and case studies.',
      linkTitle: 'View Projects',
      linkHref: '/projects',
      iconContainerStyle: { background: '#ea580c' }, // orange color for projects icon
      icon: (
        <svg width="24" height="24" fill="none" viewBox="0 0 24 24" stroke="white" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round">
          <rect x="2" y="7" width="20" height="14" rx="2" ry="2" />
          <path d="M16 21V5a2 2 0 0 0-2-2h-4a2 2 0 0 0-2 2v16" />
        </svg>
      ),
      linkColor: '#fb923c',
    },
    {
      title: 'Download',
      description: 'Download resources and study materials for offline use.',
      linkTitle: 'Go to Downloads',
      linkHref: '/download',
      iconContainerStyle: { background: '#16a34a' }, // green color for download icon
      icon: (
        <svg width="24" height="24" fill="none" viewBox="0 0 24 24" stroke="white" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round">
          <path d="M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4M7 10l5 5 5-5M12 15V3" />
        </svg>
      ),
      linkColor: '#4ade80',
    },
  ]

  return (
    <>
      {/* ── Hero Section ──────────────────────────────────────────────── */}
      <section className={styles.hero} id="home">
        <div className={styles.heroContainer}>
          <div className={styles.heroContent}>
            
            <div className={`${styles.heroBadge} animate-fade-in-up`}>
              <span className={styles.heroBadgeStar}>⭐</span> Learn. Practice. Succeed.
            </div>

            <h1 className={`${styles.heroTitle} animate-fade-in-up delay-1`}>
              Ace your exams with{' '}
              <br/>
              <span className={styles.heroHighlight}>AccelLearn</span>
            </h1>

            <p className={`${styles.heroSubtitle} animate-fade-in-up delay-2`}>
              Access past questions, structured courses and real world
              projects designed to help you learn smarter and achieve more.
            </p>

            <div className={`${styles.heroCTA} animate-fade-in-up delay-3`}>
              <Link href="/courses" className={styles.btnExplore}>
                Explore Courses ›
              </Link>
              <Link href="/premium" className={styles.btnPremiumOutline}>
                View Premium Plans
              </Link>
            </div>
          </div>

          <div className={`${styles.heroImage} animate-fade-in-up delay-3`}>
            {heroSlides.map((src, index) => (
              <Image
                key={src}
                src={src}
                alt={`AccelLearn hero image ${index + 1}`}
                width={800}
                height={500}
                className={`${styles.heroMockup} ${index === currentSlide ? styles.activeSlide : styles.inactiveSlide} ${styles.interactiveImage}`}
                priority={index === 0}
              />
            ))}
            
            <div className={styles.sliderControls}>
              {heroSlides.map((_, index) => (
                <button
                  key={index}
                  className={`${styles.sliderDot} ${index === currentSlide ? styles.sliderDotActive : ''}`}
                  onClick={() => goToSlide(index)}
                  aria-label={`Go to slide ${index + 1}`}
                />
              ))}
            </div>
          </div>
        </div>
      </section>

      {/* ── Feature Cards Section ──────────────────────────────────────── */}
      <section className={styles.featuresSection} id="features">
        <div className={styles.featuresContainer}>
          <div className={styles.featuresGrid}>
            {featureCards.map((card, i) => (
              <div key={i} className={`${styles.featureCard} animate-fade-in-up flex-delay-${i}`}>
                <div className={styles.featureIcon} style={card.iconContainerStyle}>
                  {card.icon}
                </div>
                <h3 className={styles.featureTitle}>{card.title}</h3>
                <p className={styles.featureDesc}>{card.description}</p>
                <Link href={card.linkHref} className={styles.featureLink} style={{ color: card.linkColor }}>
                  {card.linkTitle} &rsaquo;
                </Link>
              </div>
            ))}
          </div>
        </div>
      </section>
    </>
  )
}

