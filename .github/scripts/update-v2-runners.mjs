import { readFileSync, writeFileSync } from 'node:fs';
import { pathToFileURL } from 'node:url';

const imagesUrl = 'https://github.com/actions/runner-images#available-images';
const ubuntuVersion = /^ubuntu-[0-9]{2}\.04$/;
const windowsVersion = /^windows-[0-9]{4}$/;
const fixedRunners = ['cppcheck', 'release_ubuntu', 'windows_ci', 'windows_release'];

function readCatalog(readme) {
  const section = readme.split(/^## Available Images\s*$/m)[1]?.split(/^#{1,3} /m)[0];
  if (!section?.includes('| Image | Architecture | YAML Label | Included Software |')) {
    throw new Error('The runner image catalog is missing the Available Images table.');
  }

  const images = new Map();
  for (const row of section.split('\n')) {
    if (!row.startsWith('|')) continue;
    const [, name, architecture, labels] = row.split('|');
    if (architecture?.trim() !== 'x64' || !labels) continue;

    const status = /\bdeprecated\b/i.test(name) ? 'deprecated'
      : /\b(beta|preview)\b/i.test(name) ? 'preview'
      : 'available';
    for (const [, label] of labels.matchAll(/\x60(ubuntu-[0-9]{2}\.04|windows-[0-9]{4})\x60/g)) {
      if (images.has(label)) throw new Error('Duplicate runner label in the catalog: ' + label);
      images.set(label, status);
    }
  }

  for (const family of [ubuntuVersion, windowsVersion]) {
    const hasStableImage = [...images].some(([label, status]) => family.test(label) && status === 'available');
    if (!hasStableImage) throw new Error('The catalog is missing a stable x64 runner family.');
  }
  return images;
}

function readAnnouncements(issues) {
  if (!Array.isArray(issues)) throw new Error('Expected a list of runner image announcements.');
  const announcements = new Map();

  for (const { title, html_url: url } of issues) {
    if (typeof title !== 'string' || typeof url !== 'string') continue;
    if (!/^https:\/\/github\.com\/actions\/runner-images\/issues\/[0-9]+$/.test(url)) continue;

    const clean = title.replace(/^\[[^\]]+\]\s*/, '').replaceAll('\x60', '');
    const image = /^(?:the )?(Ubuntu|Windows(?: Server)?) ([0-9]+(?:\.[0-9]+)?)\s+((?:based |actions )?runner images?\b.*|(?:image )?retirement\b.*)/i.exec(clean);
    if (!image || !/\b(deprecat\w*|retir\w*|unsupported)\b/i.test(image[3])) continue;

    const isUbuntu = /^Ubuntu$/i.test(image[1]);
    const version = isUbuntu && !image[2].includes('.') ? image[2] + '.04' : image[2];
    const label = (isUbuntu ? 'ubuntu-' : 'windows-') + version;
    const format = isUbuntu ? ubuntuVersion : windowsVersion;
    if (format.test(label) && !announcements.has(label)) announcements.set(label, url);
  }

  return announcements;
}

function validateLinuxList(name, labels) {
  if (!Array.isArray(labels) || labels.length === 0 || labels.some(label =>
    typeof label !== 'string' || !ubuntuVersion.test(label) || /[\r\n]/.test(label)
  ) || new Set(labels).size !== labels.length) {
    throw new Error(name + ' must contain unique Ubuntu LTS runner labels.');
  }
}

export function planRunnerUpdate(matrix, readme, issues) {
  if (!matrix || typeof matrix !== 'object') throw new Error('Missing runner configuration.');
  validateLinuxList('linux', matrix.linux);
  validateLinuxList('linux_candidates', matrix.linux_candidates);
  const images = readCatalog(readme);
  const announcements = readAnnouncements(issues);

  function status(label) {
    if (images.get(label) === 'deprecated') return 'deprecated';
    if (announcements.has(label)) return 'retirement announced';
    return images.get(label) ?? 'removed';
  }

  function link(label) {
    return announcements.get(label) ?? imagesUrl;
  }

  const warnings = [];
  for (const key of fixedRunners) {
    const label = matrix[key];
    if (typeof label !== 'string' || /[\r\n]/.test(label)) throw new Error('Invalid fixed runner: ' + key);
    if ((ubuntuVersion.test(label) || windowsVersion.test(label)) &&
        !['available', 'preview'].includes(status(label))) {
      warnings.push(key + ' stays on ' + label + ' (' + status(label) + '): ' + link(label));
    }
  }

  const linux = matrix.linux.filter(label => ['available', 'preview'].includes(status(label)));
  const changes = matrix.linux.filter(label => !linux.includes(label)).map(label =>
    '- Drop ' + label + ' (' + status(label) + '): ' + link(label)
  );
  const newest = [...matrix.linux].sort().at(-1);

  for (const label of [...images.keys()].filter(label => ubuntuVersion.test(label)).sort()) {
    if (label <= newest || matrix.linux.includes(label) || status(label) !== 'available') continue;
    if (!matrix.linux_candidates.includes(label)) {
      warnings.push(label + ' is available; verify v2 compatibility before adding it to linux_candidates.');
      continue;
    }
    linux.push(label);
    changes.push('- Add ' + label + ': ' + imagesUrl);
  }

  if (linux.length === 0) {
    throw new Error('No approved Linux runner would remain. Review the runner matrix before retiring ' +
      matrix.linux.join(', ') + '.');
  }

  return { linux, changes, warnings };
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  const [matrixFile, catalogFile, announcementsFile, planFile] = process.argv.slice(2);
  if (!planFile || process.argv.length !== 6) {
    throw new Error('Usage: update-v2-runners.mjs <matrix.json> <catalog.md> <announcements.json> <plan.json>');
  }
  const plan = planRunnerUpdate(
    JSON.parse(readFileSync(matrixFile, 'utf8')),
    readFileSync(catalogFile, 'utf8'),
    JSON.parse(readFileSync(announcementsFile, 'utf8')),
  );

  writeFileSync(planFile, JSON.stringify(plan) + '\n');
  console.log('## v2 runner update\n');
  console.log(plan.changes.length ? plan.changes.join('\n') : 'No eligible runner updates.');
  if (plan.warnings.length) console.log('\n' + plan.warnings.map(warning => '- ' + warning).join('\n'));
}
