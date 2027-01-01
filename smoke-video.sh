#!/bin/bash
# Diagnose playback locally within a running agent without fetching media.
set -euo pipefail
[[ $EUID = 0 && $# = 1 ]]
key=$1
page=$(agentctl exec "$key" mktemp --suffix=.html /tmp/atelier-video.XXXXXXXX)
html='<!doctype html><meta charset="utf-8"><title>Atelier video pending</title>
<h1>Test vidéo Atelier</h1><video muted controls width="320"></video><pre></pre>
<script>
(async () => {
    const video = document.querySelector("video");
    const canvas = document.createElement("canvas");
    canvas.width = 160;
    canvas.height = 90;
    const context = canvas.getContext("2d");
    const stream = canvas.captureStream(10);
    const recorder = new MediaRecorder(stream, {mimeType:"video/webm"});
    const chunks = [];
    recorder.ondataavailable = event => chunks.push(event.data);
    const recorded = new Promise((resolve, reject) => {
        recorder.onstop = resolve;
        recorder.onerror = reject;
    });
    recorder.start();
    for (let frame = 0; frame < 16; frame++) {
        context.fillStyle = frame % 2 ? "#213733" : "#1c2126";
        context.fillRect(0, 0, 160, 90);
        context.fillStyle = "#70dfbb";
        context.fillRect(frame * 8, 35, 20, 20);
        await new Promise(resolve => setTimeout(resolve, 100));
    }
    recorder.stop();
    await recorded;
    stream.getTracks().forEach(track => track.stop());
    const played = new Promise(resolve => {
        video.addEventListener("ended", resolve, {once:true});
    });
    video.src = URL.createObjectURL(new Blob(chunks, {type:"video/webm"}));
    await video.play();
    await played;
    const quality = video.getVideoPlaybackQuality();
    if (!quality.totalVideoFrames || !video.currentTime) throw Error("Aucune image décodée");
    const h264 = video.canPlayType("video/mp4; codecs=avc1.42E01E") || "indisponible";
    const report = "WebM OK " + quality.totalVideoFrames + " images, " +
        quality.droppedVideoFrames + " perdues, H264 " + h264;
    document.querySelector("pre").textContent = report;
    document.title = "Atelier video " + report;
})().catch(error => {
    document.title = "Atelier video ERROR " + error;
    document.querySelector("pre").textContent = String(error);
});
</script>'
agentctl exec "$key" bash -c 'printf "%s" "$2" > "$1"; chmod 644 "$1"' video "$page" "$html"
agentctl browser "$key" "file://$page"
for attempt in {1..25}; do
    title=$(agentctl windows "$key" | python3 -c '
import sys, json
def walk(node):
    yield node
    for child in node.get("nodes", []) + node.get("floating_nodes", []):
        yield from walk(child)
print(next((n["name"] for n in walk(json.load(sys.stdin))
            if (n.get("name") or "").startswith("Atelier video ") and
            "pending" not in n["name"]), ""))
')
    [[ $title != *'ERROR'* ]] || { echo "$title" >&2; exit 1; }
    if [[ -n $title ]]; then echo "$title"; exit; fi
    sleep 1
done
agentctl doctor "$key" || true
echo 'La lecture locale n’a pas abouti dans le délai.' >&2
exit 1
