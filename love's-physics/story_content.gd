extends RefCounted

# Maps own their editable conversations; this catalog only defines the reward set.
const BUNDLED := {
	1:preload("res://maps/主线 01 牵手.json"),
	2:preload("res://maps/主线 02 坚定不移.json"),
	3:preload("res://maps/主线 03 放手.json"),
	4:preload("res://maps/主线 04 距离.json"),
	5:preload("res://maps/主线 05 奉献.json"),
	6:preload("res://maps/主线 06 理解.json"),
	7:preload("res://maps/主线 07 我认为.json"),
	8:preload("res://maps/主线 08 我爱你.json"),
}

const CHAPTERS := {
  "1": {
    "rewards": {
      "gems_1": {
        "description": "收齐牵手关的水晶之心",
        "flavor": "这点远路，值了。",
        "icon": "gems_1",
        "priority": 1,
        "title": "顺路带颗心"
      },
      "meet": {
        "description": "第一次走到彼此身边",
        "flavor": "总算碰头了。",
        "icon": "meet",
        "priority": 1,
        "title": "一见钟情"
      },
      "shoulder": {
        "description": "从搭档头顶实际起跳",
        "flavor": "借你肩膀一下。",
        "icon": "shoulder",
        "priority": 2,
        "title": "肩得住"
      }
    }
  },
  "2": {
    "rewards": {
      "gems_2": {
        "description": "收齐坚定不移关的三颗水晶",
        "flavor": "这几颗还真不好拿。",
        "icon": "gems_2",
        "priority": 1,
        "title": "高处的心"
      },
      "steady": {
        "description": "被弹簧送出后，趁高速腾空成功固定",
        "flavor": "再快也能站住。",
        "icon": "steady",
        "priority": 2,
        "title": "钉子户"
      },
      "support": {
        "description": "固定时实际牵住搭档",
        "flavor": "接住了，先别松。",
        "icon": "support",
        "priority": 2,
        "title": "互帮互助"
      }
    }
  },
  "3": {
    "rewards": {
      "gems_3": {
        "description": "收齐放手关的三颗水晶",
        "flavor": "绳子没白忙。",
        "icon": "gems_3",
        "priority": 1,
        "title": "荡远一点"
      },
      "pin": {
        "description": "主动松绳后，越过至少 140 像素并安全落地",
        "flavor": "这次真敢松手了。",
        "icon": "pin",
        "priority": 2,
        "title": "放心放手"
      }
    }
  },
  "4": {
    "rewards": {
      "distance": {
        "description": "拉开与靠近都实际激活过距离板，再共同到达检查点",
        "flavor": "远一点，近一点，刚刚好。",
        "icon": "clear_4",
        "priority": 2,
        "title": "有远有近"
      },
      "gems_4": {
        "description": "收齐距离关的两颗水晶",
        "flavor": "为了这颗，配合一下。",
        "icon": "gems_4",
        "priority": 1,
        "title": "多走这一步"
      },
      "perfect_4": {
        "description": "从本次起点无失败、全水晶通关距离关",
        "flavor": "这次一个都没落下。",
        "icon": "perfect_4",
        "priority": 3,
        "title": "You jump, I jump"
      }
    }
  },
  "5": {
    "rewards": {
      "exchange": {
        "description": "两个人各成功奉献一次",
        "flavor": "你送我一段，我也送你一段。",
        "icon": "exchange",
        "priority": 2,
        "title": "双向奔赴"
      },
      "gems_5": {
        "description": "收齐奉献关的水晶之心",
        "flavor": "这把力气用对了。",
        "icon": "gems_5",
        "priority": 1,
        "title": "送你上去"
      }
    }
  },
  "6": {
    "rewards": {
      "gems_6": {
        "description": "收齐理解关的水晶之心",
        "flavor": "这边不行，就换边试。",
        "icon": "gems_6",
        "priority": 1,
        "title": "换个办法"
      },
      "zone": {
        "description": "两人都经历过限制自身技能的区域，再一起通关",
        "flavor": "这下知道你刚才有多难了。",
        "icon": "zone",
        "priority": 2,
        "title": "哦，原来是这样"
      }
    }
  },
  "7": {
    "rewards": {
      "gems_7": {
        "description": "收齐我认为关的水晶之心",
        "flavor": "亮的那颗，这回是真的。",
        "icon": "gems_7",
        "priority": 1,
        "title": "这次看准了"
      },
      "see": {
        "description": "两人都实际踩过自己的分色平台，再共同启用检查点",
        "flavor": "差点又猜错了。",
        "icon": "clear_7",
        "priority": 2,
        "title": "先看看再说"
      }
    }
  },
  "8": {
    "rewards": {
      "final": {
        "description": "本次关卡完成踩肩、搭档钩锁、有效奉献，再一起通关",
        "flavor": "喊一声，我还在。",
        "icon": "final",
        "priority": 2,
        "title": "我在这里"
      },
      "gems_8": {
        "description": "收齐最后一关的水晶之心",
        "flavor": "人和心，都到齐了。",
        "icon": "gems_8",
        "priority": 1,
        "title": "都带走吧"
      }
    }
  }
}
