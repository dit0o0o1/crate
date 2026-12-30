"use client";

import React, { useEffect, useState } from "react";
import { Star, X } from "lucide-react";
import { formatStampDate, paletteForSeed, stableHash } from "@/lib/format";

export function SectionRuleHeader({
  title,
  trailing,
}: {
  title: string;
  trailing?: React.ReactNode;
}) {
  return (
    <div className="section-rule">
      <span className="small-caps-label">{title}</span>
      <span className="section-rule-line" />
      {trailing}
    </div>
  );
}

export function CoverArtwork({
  title,
  artist,
  artworkURL,
  seed,
  size,
  radius = 5,
  shadow = false,
}: {
  title: string;
  artist: string;
  artworkURL?: string | null;
  seed: string;
  size?: number;
  radius?: number;
  shadow?: boolean;
}) {
  const [imgFailed, setImgFailed] = useState(false);
  const palette = paletteForSeed(seed);
  const showImage = Boolean(artworkURL && !imgFailed);

  return (
    <div
      style={{
        position: "relative",
        width: size ? `${size}px` : "100%",
        height: size ? `${size}px` : undefined,
        aspectRatio: "1 / 1",
        borderRadius: `${radius}px`,
        overflow: "hidden",
        flexShrink: 0,
        border: "1px solid rgba(0, 0, 0, 0.08)",
        boxShadow: shadow ? "var(--shadow-cover)" : undefined,
        background: `linear-gradient(135deg, ${palette.bg}, ${palette.secondary})`,
      }}
    >
      {showImage ? (
        // eslint-disable-next-line @next/next/no-img-element
        <img
          src={artworkURL!}
          alt={`${title} by ${artist}`}
          loading="lazy"
          onError={() => setImgFailed(true)}
          style={{
            width: "100%",
            height: "100%",
            objectFit: "cover",
            display: "block",
          }}
        />
      ) : (
        <div
          style={{
            width: "100%",
            height: "100%",
            position: "relative",
            padding: "10%",
            display: "flex",
            flexDirection: "column",
            justifyContent: "flex-end",
            color: palette.ink,
          }}
        >
          <div
            style={{
              position: "absolute",
              width: "46%",
              height: "46%",
              borderRadius: "999px",
              background: palette.accent,
              opacity: 0.72,
              top: "14%",
              right: "14%",
            }}
          />
          {(!size || size >= 84) && (
            <div style={{ position: "relative", zIndex: 1 }}>
              <div
                style={{
                  fontFamily: "var(--font-serif), Georgia, serif",
                  fontWeight: 700,
                  fontSize: size ? `${Math.max(10, size * 0.095)}px` : "0.9rem",
                  lineHeight: 1.12,
                  overflow: "hidden",
                  display: "-webkit-box",
                  WebkitLineClamp: 2,
                  WebkitBoxOrient: "vertical",
                }}
              >
                {title}
              </div>
              <div
                style={{
                  fontSize: size ? `${Math.max(7, size * 0.055)}px` : "0.62rem",
                  letterSpacing: "0.08em",
                  textTransform: "uppercase",
                  opacity: 0.75,
                  marginTop: "2px",
                  whiteSpace: "nowrap",
                  overflow: "hidden",
                  textOverflow: "ellipsis",
                }}
              >
                {artist}
              </div>
            </div>
          )}
        </div>
      )}
    </div>
  );
}

export function ArtistPortrait({
  name,
  imageURL,
  seed,
  size = 54,
}: {
  name: string;
  imageURL?: string | null;
  seed: string;
  size?: number;
}) {
  const [imgFailed, setImgFailed] = useState(false);
  const palette = paletteForSeed(seed || name);
  const initials = name
    .split(/\s+/)
    .slice(0, 2)
    .map((p) => p[0] || "")
    .join("")
    .toUpperCase();

  return (
    <div
      style={{
        width: `${size}px`,
        height: `${size}px`,
        borderRadius: "999px",
        overflow: "hidden",
        flexShrink: 0,
        border: `${size > 70 ? 3 : 1.5}px solid var(--paper-raised)`,
        boxShadow: "0 4px 12px rgba(0,0,0,0.14)",
        background: `linear-gradient(135deg, ${palette.bg}, ${palette.secondary})`,
        display: "flex",
        alignItems: "center",
        justifyContent: "center",
        color: palette.ink,
        fontFamily: "var(--font-serif), Georgia, serif",
        fontWeight: 600,
        fontSize: `${size * 0.34}px`,
      }}
    >
      {imageURL && !imgFailed ? (
        // eslint-disable-next-line @next/next/no-img-element
        <img
          src={imageURL}
          alt={name}
          loading="lazy"
          onError={() => setImgFailed(true)}
          style={{ width: "100%", height: "100%", objectFit: "cover", display: "block" }}
        />
      ) : (
        initials || "?"
      )}
    </div>
  );
}

export function VinylSleeve({
  title,
  artist,
  artworkURL,
  seed,
}: {
  title: string;
  artist: string;
  artworkURL?: string | null;
  seed: string;
}) {
  const [slid, setSlid] = useState(false);
  const palette = paletteForSeed(seed);

  useEffect(() => {
    const t = setTimeout(() => setSlid(true), 120);
    return () => clearTimeout(t);
  }, [seed]);

  return (
    <div className="vinyl-stage">
      <div className={`vinyl-disc ${slid ? "slid" : ""}`}>
        <div className="vinyl-label" style={{ background: palette.accent }} />
        <div className="vinyl-spindle" />
      </div>
      <div className="vinyl-sleeve-front">
        <CoverArtwork
          title={title}
          artist={artist}
          artworkURL={artworkURL}
          seed={seed}
          size={196}
          radius={6}
        />
      </div>
    </div>
  );
}

export function CompactStars({
  rating,
  accent = false,
  size = 11,
}: {
  rating: number;
  accent?: boolean;
  size?: number;
}) {
  if (rating <= 0) return null;
  return (
    <span
      style={{ display: "inline-flex", alignItems: "center", gap: "1.5px" }}
      aria-label={`${rating} out of 5 stars`}
    >
      {[1, 2, 3, 4, 5].map((star) => (
        <Star
          key={star}
          size={size}
          fill={star <= rating ? (accent ? "var(--accent)" : "var(--ink)") : "none"}
          stroke={star <= rating ? (accent ? "var(--accent)" : "var(--ink)") : "var(--ink-tertiary)"}
          strokeWidth={1.8}
        />
      ))}
    </span>
  );
}

export function InteractiveStars({
  rating,
  onChange,
  size = 22,
  inkColor = "var(--accent)",
}: {
  rating: number;
  onChange: (next: number) => void;
  size?: number;
  inkColor?: string;
}) {
  return (
    <div style={{ display: "inline-flex", alignItems: "center", gap: "6px" }}>
      {[1, 2, 3, 4, 5].map((star) => (
        <button
          key={star}
          type="button"
          className="btn-plain"
          aria-label={`${star} ${star === 1 ? "star" : "stars"}`}
          onClick={() => onChange(rating === star ? 0 : star)}
          style={{ display: "inline-flex", padding: "2px" }}
        >
          <Star
            size={size}
            fill={star <= rating ? inkColor : "none"}
            stroke={inkColor}
            strokeWidth={1.8}
          />
        </button>
      ))}
    </div>
  );
}

export function StickyRatingNote({
  rating,
  onChange,
}: {
  rating: number;
  onChange: (next: number) => void;
}) {
  return (
    <div className="sticky-rating" aria-label="Rating">
      <div style={{ display: "flex", gap: "3px" }}>
        {[1, 2, 3, 4, 5].map((star) => (
          <button
            key={star}
            type="button"
            className="btn-plain"
            aria-label={`${star} stars`}
            onClick={() => onChange(rating === star ? 0 : star)}
            style={{ display: "inline-flex", padding: "1px" }}
          >
            <Star
              size={15}
              fill={star <= rating ? "var(--sticky-ink)" : "none"}
              stroke="var(--sticky-ink)"
              strokeWidth={2}
            />
          </button>
        ))}
      </div>
      {rating === 0 && (
        <span style={{ fontSize: "0.62rem", opacity: 0.65, fontWeight: 500 }}>Tap to rate</span>
      )}
    </div>
  );
}

export function TapeTag({
  text,
  selected = false,
  removable = false,
  onClick,
}: {
  text: string;
  selected?: boolean;
  removable?: boolean;
  onClick?: () => void;
}) {
  const angle = ((stableHash(text) % 5) - 2) * 0.45;
  return (
    <button
      type="button"
      className={`tape-tag ${onClick ? "clickable" : ""} ${selected ? "selected" : ""}`}
      style={{ transform: `rotate(${angle}deg)` }}
      onClick={onClick}
      disabled={!onClick}
    >
      <span>{text}</span>
      {removable && <X size={11} strokeWidth={2.5} />}
    </button>
  );
}

export function DiscoveryField({ value, onChange }: {
  value: string;
  onChange: (date: string) => void;
}) {
  return (
    <div style={{ display: "flex", alignItems: "center", gap: 8, flexWrap: "wrap" }}>
      <label style={{ display: "flex", alignItems: "center", gap: 8, flex: 1, justifyContent: "space-between" }}>
        <span style={{ fontSize: "0.85rem" }}>Discovered (optional)</span>
        <input type="date" className="crate-input" style={{ width: "auto", minWidth: 0 }}
          value={value} onChange={(event) => onChange(event.target.value)} />
      </label>
      {value && <button type="button" className="btn-plain" onClick={() => onChange("")}>Clear</button>}
    </div>
  );
}

export function DiscoveredStamp({ date }: { date: string | null }) {
  if (!date) return null;
  return (
    <div className="discovered-stamp" aria-label={`Discovered ${date}`}>
      <span style={{ fontSize: "5.8px", fontWeight: 700, letterSpacing: "0.06em" }}>
        DISCOVERED
      </span>
      <span style={{ fontSize: "9px", fontWeight: 700, lineHeight: 1.25 }}>
        {formatStampDate(date)}
      </span>
      <span style={{ fontSize: "5.6px", fontWeight: 600, letterSpacing: "0.1em" }}>CRATE</span>
    </div>
  );
}
