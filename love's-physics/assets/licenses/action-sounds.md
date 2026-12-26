# 动作拟音改版

本目录 actions 中的 WAV 是对用户工作区“云端邮局-音画补充包/SFX/impact-sounds”内 Kenney CC0 音效的剪辑与处理，包含蹬地、身体接触、脚步、木材、金属与玻璃声音。每个文件的原素材名、时长与校验值记录在 assets/audio/actions/sources.json。原许可保留在 assets/licenses/impact-sounds.txt。

动作设计参考了 Kevin Regamey 的公开访谈中关于按表面分别制作动作拟音的经验。
https://www.nintendolife.com/features/the-secrets-of-sounds-and-the-joy-of-door-noises-an-interview-with-celestes-audio-designer

游戏实际音源来自现有素材库。本轮未下载或采用 Celeste 的音乐、录音或 FMOD 工程。

离线处理脚本为 tools/build_action_audio.py，需要 Python、NumPy、SciPy、ffmpeg，原素材包位于工程上一级。处理包括去除开头空白、按频段滤波、缩短尾部、低强度叠层、边缘淡化和统一峰值。运行游戏只需要已经导出的 WAV，无需 Python 或这些工具。

previews/action-sounds.wav 的顺序为起跳、轻落地、重落地、坚定不移、奉献、钩锁，用于快速比较声音质感。游戏中还会应用事件音量、落地力度和本机音量设置。
