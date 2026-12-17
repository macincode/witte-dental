import 'package:flutter/material.dart';

class OnboardingPage {
  const OnboardingPage({
    required this.title,
    required this.description,
    required this.iconData,
    required this.gradientColors,
    required this.badge,
    required this.highlights,
  });

  final String title;
  final String description;
  final String iconData;
  final List<Color> gradientColors;
  final String badge;
  final List<String> highlights;
}

class OnboardingData {
  static final List<OnboardingPage> pages = [
    const OnboardingPage(
      badge: 'PRACTICE SUITE',
      title: 'Unified Dental Care',
      description:
          'Manage appointments, chairside queues, and multi-branch clinic schedules effortlessly in one place.',
      iconData: 'dental_practice',
      gradientColors: [Color(0xFF0F2D6B), Color(0xFF145BD9)],
      highlights: ['Chairside Queue', 'Smart Calendar', 'Multi-Branch'],
    ),
    const OnboardingPage(
      badge: 'AI & DIAGNOSTICS',
      title: 'Clinical Co-Pilot & Charting',
      description:
          'Interactive 32-tooth FDI charting, in-app DICOM scan viewing, and AI-powered clinical summaries.',
      iconData: 'clinical_ai',
      gradientColors: [Color(0xFF1E3A8A), Color(0xFF0284C7)],
      highlights: ['FDI Tooth Chart', 'DICOM Viewer', 'AI Summaries'],
    ),
    const OnboardingPage(
      badge: 'TEAM WORKFLOW',
      title: 'Role-Ready Workspaces',
      description:
          'Tailored dashboards for Admins, Doctors, Clinical Assistants, Lab, Radiology, Pharmacy, and Auditors.',
      iconData: 'team_roles',
      gradientColors: [Color(0xFF0F5257), Color(0xFF0D9488)],
      highlights: ['Lab & Sterilization', 'Pharmacy FEFO', 'Payroll'],
    ),
    const OnboardingPage(
      badge: 'PATIENT PORTAL',
      title: 'Care & Billing Simplified',
      description:
          'Family UHID profiles, visit timelines, digital prescriptions, and instant online payments.',
      iconData: 'patient_portal',
      gradientColors: [Color(0xFF145BD9), Color(0xFF0EA5E9)],
      highlights: ['Family UHID', 'Visit Timeline', 'Instant Pay'],
    ),
  ];
}
