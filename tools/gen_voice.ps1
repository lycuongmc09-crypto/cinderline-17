
Add-Type -AssemblyName System.Speech
$outDir = "C:\Users\Admin\Downloads\cinderline-17\.work-until\raw-voice"
New-Item -ItemType Directory -Force -Path $outDir | Out-Null
function Escape-Xml([string]$s){ return [System.Security.SecurityElement]::Escape($s) }
function Synth($voice, $id, $text, $ratePct, $pitchPct){
  $s = New-Object System.Speech.Synthesis.SpeechSynthesizer
  try {
    $s.SelectVoice($voice)
  } catch { Write-Output "VOICE_FAIL $voice $_"; }
  $s.Rate = 0
  $s.Volume = 100
  $fmt = New-Object System.Speech.AudioFormat.SpeechAudioFormatInfo(44100, [System.Speech.AudioFormat.AudioBitsPerSample]::Sixteen, [System.Speech.AudioFormat.AudioChannel]::Mono)
  $path = Join-Path $outDir ($id + ".wav")
  $s.SetOutputToWaveFile($path, $fmt)
  if($pitchPct -ne 0 -or $ratePct -ne 0){
    $esc = Escape-Xml $text
    $ssml = '<?xml version="1.0" encoding="UTF-8"?><speak version="1.0" xmlns="http://www.w3.org/2001/10/synthesis" xml:lang="en-US"><prosody rate="' + $ratePct + '%" pitch="' + $pitchPct + '%">' + $esc + '</prosody></speak>'
    $s.SpeakSsml($ssml)
  } else {
    $s.Speak($text)
  }
  $s.SetOutputToNull()
  $s.Dispose()
  Write-Output "done $id"
}
$zira = "Microsoft Zira Desktop"
$david = "Microsoft David Desktop"
$lines = @(
  @("intro_1","Meridian Seventeen. Once they called it the city of glass. Now it only remembers how to kneel."),
  @("intro_2","I'm Nightjar. You're Relay Nine. That key in your harness is the only voice this city has left."),
  @("intro_3","Directorate checkpoints are sealing the district. Get to the Ashen Quarter, and don't let them scan you."),
  @("ch1_start","Welcome to the Ashen Quarter, Relay. The checkpoint ahead is blind on the east side. Find a way through."),
  @("ch1_barricade","They've jammed the gate. Use the Vector Clamp on that fuel canister. Pick it up, then launch it at the barricade."),
  @("ch1_clear","Gate's open. Move through before the Sentinel patrol reacquires you."),
  @("ch2_start","Dry Canal. The Silence Protocol drained it for the foundries. Keep low, and watch for the husks. They used to be citizens."),
  @("ch2_valve","The sluice is jammed. Find the two valves, bring the pressure up, and the canal will do the rest."),
  @("ch2_done","Sluice is open. Get to the foundry lift."),
  @("ch3_start","Foundry Line. This is where they melt down the truth. Pulse rounds burn through Sentinel plating faster than their shields recharge."),
  @("ch3_power","The gantry lift is dead. Route power to the lift console. Three breakers. I'll light them up on your HUD."),
  @("ch3_lift","Lift is live. All the way to the Relay Spire. You're doing well, Relay."),
  @("ch4_start","Relay Spire. The broadcast array is at the top. Warden controls the lock. He won't let you through with words."),
  @("ch4_warden","That's Warden. Hit him while his shield is down, and aim for the core when it opens."),
  @("ch4_core","His shield is down! Pour everything you have into the core!"),
  @("ch4_win","Signal is live. Meridian, this is Nightjar. The Silence is broken. If you can hear this, you are not alone."),
  @("end","The fires of Meridian Seventeen are still burning. But for the first time in seventeen years, so is hope. This is Relay Nine, signing off."),
  @("death_1","Relay? Relay, answer me! Come on..."),
  @("pickup_clamp","Vector Clamp online. Aim at a marked object, pull it in with left mouse button, and launch it with the right."),
  @("low_health","You're bleeding out. Find a stim, or don't make me do this alone."),
  @("checkpoint","Checkpoint synced. Signal is still ours.")
)
foreach($l in $lines){ Synth $zira $l[0] $l[1] 0 0 }
$warden = @(
  @("warden_taunt","You carry a voice they fear. I will fold it into silence."),
  @("warden_phase","The Silence is mercy. You are only noise."),
  @("warden_death","No... the signal... it cannot...")
)
foreach($l in $warden){ Synth $david $l[0] $l[1] -15 -10 }
Write-Output "ALL_TTS_DONE"
