---
name: Pragma Sonar Clean Code
summary:
  es: Skill de IA para escribir Java y Angular sin issues ni hotspots, con cobertura general combinada de SonarQube entre 90 % y 100 %.
  en: AI skill for issue-free Java and Angular code with 90-100% overall combined SonarQube coverage.
description:
  es: Guía a Kiro, Gemini, Claude o Copilot al construir y migrar servicios. Incluye snapshots fechados de los perfiles Java y TypeScript, un verificador estático offline que declara sus límites, consultas live con el acceso propio de cada persona y un flujo extensible para otros lenguajes. La meta interna es cero issues, cero hotspots por revisar y cobertura general de SonarQube entre 90 % y 100 %.
  en: Guides Kiro, Gemini, Claude, or Copilot while building and migrating services. It includes dated Java and TypeScript profile snapshots, an offline pre-check that states its limits, live queries with each user's own access, and an extensible workflow for other languages. Its internal target is zero issues, zero hotspots to review, and 90-100% overall SonarQube coverage.
install: 'git clone https://github.com/somospragma/backend-architecture-design-site-docs && cd backend-architecture-design-site-docs/.claude/skills/pragma-sonar-clean-code && ./scripts/install.sh --kiro'
kind: plugin
# La skill se instala dentro de otra herramienta, por eso se clasifica como plugin.
disciplines: [quality, devsecops]
languages: [java, typescript]
technologies: [spring-boot, spring-webflux, gradle, angular, sonarqube, kiro]
origin: official
owners: [jhcaraba-pragma]
repository: https://github.com/somospragma/backend-architecture-design-site-docs
status: experimental
license: Apache-2.0
docs:
  mode: hosted
tags: [sonarqube, calidad, quality, quality gate, code smells, security hotspots, cobertura, coverage, quality profile, skill, kiro, java, angular, typescript, ia, ai, agente, agent]
lastReviewed: 2026-12-10
draft: false
---
