var dealType = "dayDeal";
$(function () {
  /* 市场数据 */
  if ($("#market-data-new").length > 0) {
    // 基金市场总览
    getMarketData();
    // 成交概况
    marketDataFun();
    dataDescChange(false, true);
    $("#mob-deal-date").on("change", function () {
      if ($(this).val() == "") {
        $(this).css("width", "140px");
      }
    });
    $(".trans-date-line .exp-exc,.mob-trans-overv .exp-exc").on("click", function () {
      var isPc = $(this).attr("data");
      var params = {};
      var selDate;
      if (isPc == "pc") {
        selDate = $("#deal-date").val();
      } else if (isPc == "mob") {
        selDate = $("#mob-deal-date").val();
      }

      if (dealType == "dayDeal") {
        var url = $api.exportDealSurvey_day;
        params = {
          TRADE_DATE: selDate,
        };
      } else if (dealType == "weekDeal") {
        var url = $api.exportDealSurvey_week;
        var monday = getXDayString(selDate, 1);
        var sunday = getXDayString(selDate, 7);
        params = {
          START_DATE: monday,
          END_DATE: sunday,
        };
      } else if (dealType == "monthDeal") {
        var url = $api.exportDealSurvey_month;
        var d;
        if (isPc == "pc") {
          d = $(".month-y").eq(0).val() + "-" + $(".month-m").eq(0).val()
        } else if (isPc == "mob") {
          d = $(".month-y").eq(1).val() + "-" + $(".month-m").eq(1).val()
        }
        params = {
          TRADE_DATE: d,
        };
      } else if (dealType == "yearDeal") {
        var url = $api.exportDealSurvey_year;
        var d;
        if (isPc == "pc") {
          d = $(".year-y").eq(0).val();
        } else if (isPc == "mob") {
          d = $(".year-y").eq(1).val();
        }
        params = {
          TRADE_DATE: d,
        };
      }
      for (var key in params) {
        url += "&" + key + "=" + params[key];
      }
      var link = document.createElement('a');
      //设置下载的文件名
      link.download = "excel";
      link.style.display = 'none';
      //设置下载路径
      link.href = url;
      //触发点击
      document.body.appendChild(link);
      link.click();
      //移除节点
      document.body.removeChild(link);
    });
  }

  //市场数据 - 基金产品明细表 
  fundDetail(1)
})

//基金市场总览
function getMarketData() {
  ajaxJsonp($api.marketData_New, "get", {}, function (res) {
    var result = res.result;
    var marketData;
    for (var i = 0; i < result.length; i++) {
      var fundType = result[i].FUND_TYPE;
      $(".fdtype-list tr:nth-child(1) > td:nth-child(1)").html("ETF")
      $(".fdtype-list tr:nth-child(2) > td:nth-child(1)").html("LOF")
      $(".fdtype-list tr:nth-child(3) > td:nth-child(1)").html("公募REITs")
      $(".fdtype-list tr:nth-child(4) > td:nth-child(1)").html("实时申赎货币市场基金")
      if (fundType == "fund00") { // 全部基金
        marketData = result[i];
        $(".overall_num").html(marketData.SCALE);
        $(".turnover_num").html(marketData.TRADE_VOL_YEAR);
        $(".amount_num").html(marketData.TRADE_AMT_YEAR);
        $(".product_num").html(marketData.LIST_NUM);
        var upDate = marketData.TRADE_DATE.substring(0, 10);
        $(".update-time").html("(" + upDate + "更新)");
      } else if (fundType == 'fund01') { // ETF
        $(".fdtype-list tr:nth-child(1) > td:nth-child(2)").html(result[i].SCALE)
        $(".fdtype-list tr:nth-child(1) > td:nth-child(3)").html(result[i].LIST_NUM)
        $(".fdtype-list tr:nth-child(1) > td:nth-child(4)").html(result[i].TRADE_VOL_YEAR)
        $(".fdtype-list tr:nth-child(1) > td:nth-child(5)").html(result[i].TRADE_AMT_YEAR)
      } else if (fundType == 'fund02') { // LOF
        $(".fdtype-list tr:nth-child(2) > td:nth-child(2)").html(result[i].SCALE)
        $(".fdtype-list tr:nth-child(2) > td:nth-child(3)").html(result[i].LIST_NUM)
        $(".fdtype-list tr:nth-child(2) > td:nth-child(4)").html(result[i].TRADE_VOL_YEAR)
        $(".fdtype-list tr:nth-child(2) > td:nth-child(5)").html(result[i].TRADE_AMT_YEAR)
      } else if (fundType == 'fund03') { // 公募REITs
        $(".fdtype-list tr:nth-child(3) > td:nth-child(2)").html(result[i].SCALE)
        $(".fdtype-list tr:nth-child(3) > td:nth-child(3)").html(result[i].LIST_NUM)
        $(".fdtype-list tr:nth-child(3) > td:nth-child(4)").html(result[i].TRADE_VOL_YEAR)
        $(".fdtype-list tr:nth-child(3) > td:nth-child(5)").html(result[i].TRADE_AMT_YEAR)
      } else if (fundType == 'fund04') { // 实时申赎货币市场基金
        $(".fdtype-list tr:nth-child(4) > td:nth-child(2)").html(result[i].SCALE)
        $(".fdtype-list tr:nth-child(4) > td:nth-child(3)").html(result[i].LIST_NUM)
        $(".fdtype-list tr:nth-child(4) > td:nth-child(4)").html(result[i].TRADE_VOL_YEAR)
        $(".fdtype-list tr:nth-child(4) > td:nth-child(5)").html(result[i].TRADE_AMT_YEAR)
      }
    }
  }, function (err) {
    console.log(err);
  });

}

//市场数据栏目
function marketDataFun() {
  var date = new Date();
  var y = date.getFullYear();
  var m = date.getMonth() + 1;
  var d = date.getDate();
  m = m >= 10 ? m : "0" + m;
  d = d >= 10 ? d : "0" + d;
  //成交概况-PC
  $('.pc-tab-date').html('本' + $('[act-dat="true"]').html().trim().split('')[1] + '情况 ');
  $(".tit-mod").css('display', 'block');
  var htmlcon = "<div>注：本栏目发布的基金合计数据不包含基金回购数据</div>";
  var htmlday = htmlcon + "<div><a href='http://www.sse.com.cn/market/funddata/overview/day/index_his.shtml'style='font-size:12px;font-weight:normal;float:inherit;color:#0073c8;'  target='_blank'>更多历史数据，请点击此处</a></div>";
  var htmlmonth = htmlcon + "<div><a href='http://www.sse.com.cn/market/funddata/overview/monthly/index_his.shtml'style='font-size:12px;font-weight:normal;float:inherit;color:#0073c8;'  target='_blank'>更多历史数据，请点击此处</a></div>";
  var htmlyear = htmlcon + "<div><a href='http://www.sse.com.cn/market/funddata/overview/yearly/index_his.shtml'style='font-size:12px;font-weight:normal;float:inherit;color:#0073c8;'  target='_blank'>更多历史数据，请点击此处</a></div>";
  var htmlweek = htmlcon + "<div><a href='http://www.sse.com.cn/market/funddata/overview/weekly/index_his.shtml'style='font-size:12px;font-weight:normal;float:inherit;color:#0073c8;'  target='_blank'>更多历史数据，请点击此处</a></div>";
  $(".tit-mod").html(htmlday);
  $('.date-item').click(function () {
    $(this).attr('act-dat', 'true');
    $(this).siblings().attr('act-dat', 'false');
    $('.tra-t').html($(this).html().trim() + '基金情况 '); //更新tit
    dealType = $(this).attr("data");
    var conId = $(this).attr("tab");
    if (dealType == "dayDeal") {
      //var dayDate = get_lastTradeDate_global();
      $("#deal-date").val("");
      $(".deal-info1,.deal-date").show();
      $(".deal-info2,.month-date,.year-date").hide();
      $(".tit-mod").html(htmlday);
    } else if (dealType == "weekDeal") {
      $(".deal-info1,.month-date,.year-date").hide();
      $(".deal-info2,.deal-date").show();
      $(".tit-mod").html(htmlweek);
      // 暂时隐藏最低最高成交量，成交金额
      $(".deal-info2 > tr:nth-child(4)").css('display', 'none');
      $(".deal-info2 > tr:nth-child(5)").css('display', 'none');
      $(".deal-info2 > tr:nth-child(7)").css('display', 'none');
      $(".deal-info2 > tr:nth-child(8)").css('display', 'none');

    } else if (dealType == "monthDeal") {
      $(".deal-info1,.deal-date,.year-date").hide();
      $(".deal-info2,.month-date").show();
      var html = "";
      var date = new Date();
      var year = Number(date.getFullYear());
      for (var i = year; i >= 1999; i--) {
        html += "<option value='" + i + "'>" + i + "年</option>"
      }
      $(".month-y").html(html);
      date.setMonth(date.getMonth() - 1)
      date.getMonth() + 1 //获取上一个月的日期
      date.getFullYear() // 如果当前月是一月份获取是上一年的日期
      var month = date.getMonth() + 1
      month = month < 10 ? "0" + month : month;
      $(".month-m").val(month);
      $(".tit-mod").html(htmlmonth);
    } else if (dealType == "yearDeal") {
      $(".deal-info1,.deal-date,.month-date").hide();
      $(".deal-info2,.year-date").show();
      var html = "";
      var date = new Date();
      var year = Number(date.getFullYear());
      for (var i = year; i >= 1999; i--) {
        html += "<option value='" + i + "'>" + i + "年</option>"
      }
      $(".year-y").html(html);
      $(".year-y option[value='" + (year - 1) + "']").attr('selected', true); //根据值让option选中
      $(".tit-mod").html(htmlyear);
    }
    if (dealType == "weekDeal") {
      var day = get_systemDate_global();
      var dayNum = new Date(day).getDay();
      day = getXDayString(day, 5); //获取本周五
      if (!(dayNum == 6 || dayNum == 0)) {
        var friday = new Date(day);
        friday.setDate(friday.getDate() - 7);
        day = turnDateToString(friday); //获取上周五
      }
      $("#deal-date").val(day);
      $(".tit-mod").html(htmlweek);
    }
    getDealInfoData(conId, "pc", false);
    $('.pc-tab-date').html('本' + $(this).html().trim().split('')[1] + '情况 '); //更新tit

    dataDescChange(false, true); //更新日期
  });

  //成交概况-mobile
  $(".mob-tit-f").html(htmlday);
  $('.mob-date-line-item').click(function () {
    $(this).attr('mob-act-me', 'true');
    $(this).siblings().attr('mob-act-me', 'false');
    $('.mob-date-fo').html($(this).html().trim() + '基金情况 '); //更新tit
    $('.mob-tab-date').html('本' + $(this).html().trim().split('')[1] + '情况 '); //更新tit
    $(".mob-tit-f").css('display', 'block');

    dealType = $(this).attr("data");
    var conId = $(this).attr("tab");
    if (dealType == "dayDeal") {
      //var dayDate = get_lastTradeDate_global();
      $("#mob-deal-date").val("");
      $(".deal-info1,.deal-date").show();
      $(".deal-info2,.month-date,.year-date").hide();
      $(".mob-tit-f").html(htmlday);
    } else if (dealType == "weekDeal") {
      $(".deal-info1,.month-date,.year-date").hide();
      $(".deal-info2,.deal-date").show();
      $(".mob-tit-f").html(htmlweek);
    } else if (dealType == "monthDeal") {
      $(".deal-info1,.deal-date,.year-date").hide();
      $(".deal-info2,.month-date").show();
      var html = "";
      var date = new Date();
      var year = Number(date.getFullYear());
      for (var i = year; i >= 1999; i--) {
        html += "<option value='" + i + "'>" + i + "年</option>"
      }
      $(".month-y").html(html);
      var month = date.getMonth();
      month = month < 10 ? "0" + month : month;
      $(".month-m").val(month);
      $(".mob-tit-f").html(htmlmonth);
    } else if (dealType == "yearDeal") {
      $(".deal-info1,.deal-date,.month-date").hide();
      $(".deal-info2,.year-date").show();
      var html = "";
      var date = new Date();
      var year = Number(date.getFullYear());
      for (var i = year; i >= 1999; i--) {
        html += "<option value='" + i + "'>" + i + "年</option>"
      }
      $(".year-y").html(html);
      $(".mob-tit-f").html(htmlyear);
    }
    if (dealType == "weekDeal") {
      var day = new Date();
      var dayNum = new Date(day).getDay();
      day = getXDayString(day, 5); //获取本周五
      if (!(dayNum == 6 || dayNum == 0)) {
        var friday = new Date(day);
        friday.setDate(friday.getDate() - 7);
        day = turnDateToString(friday); //获取上周五
      }
      $("#mob-deal-date").val(day);
      $(".mob-tit-f").html(htmlweek);
    }
    getDealInfoData(conId, "mob", false);
    dataDescChange(false, true); //更新日期
  });

  $('.tra-query').click(function () { //点击查询
    var date;
    var type = $(this).attr("data");
    if (type == "pc") {
      date = $("#deal-date").val();
      if (date == "" && dealType == "weekDeal") {
        var day = get_systemDate_global();
        var dayNum = new Date(day).getDay();
        day = getXDayString(day, 5); //获取本周五
        if (!(dayNum == 6 || dayNum == 0)) {
          var friday = new Date(day);
          friday.setDate(friday.getDate() - 7);
          day = turnDateToString(friday); //获取上周五
        }
        $("#deal-date").val(day);
      }
      if (dealType == "monthDeal") {
        var y = Number($(".month-y").val());
        var m = Number($(".month-m").val());
        var d = new Date();
        if (d.getFullYear() == y && (d.getMonth() + 1) < m) {
          alert("查询日期不能超过当前日期！");
          return false;
        }
      }
      if (date != "" && (dealType == "dayDeal" || dealType == "weekDeal")) {
        var selTime = new Date(date).getTime();
        var currTime = new Date().getTime();
        if (selTime > currTime) {
          alert("查询日期不能超过当前日期！");
          return false;
        }
      }
      getDealInfoData($('.date-item[act-dat=true]').attr("tab"), type, true);
    } else if (type == "mob") {
      date = $("#mob-deal-date").val();
      if (date == "" && dealType == "weekDeal") {
        var day = get_systemDate_global();
        var dayNum = new Date(day).getDay();
        day = getXDayString(day, 5); //获取本周五
        if (!(dayNum == 6 || dayNum == 0)) {
          var friday = new Date(day);
          friday.setDate(friday.getDate() - 7);
          day = turnDateToString(friday); //获取上周五
        }
        $("#deal-date").val(day);
      }
      if (dealType == "monthDeal") {
        var y = Number($(".mob-month-y").val());
        var m = Number($(".mob-month-m").val());
        var d = new Date();
        if (d.getFullYear() == y && (d.getMonth() + 1) < m) {
          alert("查询日期不能超过当前日期！");
          return false;
        }
      }
      if (date != "" && (dealType == "dayDeal" || dealType == "weekDeal")) {
        var selTime = new Date(date).getTime();
        var currTime = new Date().getTime();
        if (selTime > currTime) {
          alert("查询日期不能超过当前日期！");
          return false;
        }
      }
      getDealInfoData($('.mob-date-line-item[mob-act-me=true]').attr("tab"), type, true);
    }
    dataDescChange(true, false);
  });

  var isPc = $(".trans-overv.hidden-mob").eq(0).css("display");
  if (isPc == "none") {
    getDealInfoData("1", "mob", false);
  } else {
    getDealInfoData("1", "pc", false);
  }

}

// x为星期，值为1-7，分别代表周一到周日
function getXDayString(dateStr, x) {
  var nowDate = new Date(dateStr);
  var nowDay = nowDate.getDay() ? nowDate.getDay() : 7;
  var nowRi = nowDate.getDate();
  nowDate.setDate(nowRi + x - nowDay);
  return turnDateToString(nowDate);
}

// Date类型的日期转换成YYYY-MM-DD
function turnDateToString(turnDate) {
  var year = turnDate.getFullYear();
  var month = (turnDate.getMonth() + 1).toString();
  var day = (turnDate.getDate()).toString();
  if (month.length == 1) {
    month = "0" + month;
  }
  if (day.length == 1) {
    day = "0" + day;
  }
  var dateTime = year + "-" + month + "-" + day;
  return dateTime;
}

/**
 * 更新日期
 * @param isSearch 是否点击的搜索
 * @param isFirst 是否第一次加载
 */
function dataDescChange(isSearch, isFirst) {
  var isPc = $(".trans-overv.hidden-mob").eq(0).css("display");
  var traD = "";
  var traDStr = "";
  if (dealType == "dayDeal") {
    if (isPc == "none") {
      traD = $("#mob-deal-date").val();
    } else {
      traD = $("#deal-date").val();
    }
    traDStr = "（统计数据 " + traD + "）"
  } else if (dealType == "weekDeal") {
    var day;
    if (isPc == "none") {
      day = $("#mob-deal-date").val();
    } else {
      day = $("#deal-date").val();
    }
    var dayNum = new Date(day).getDay();
    day = getXDayString(day, 5); //获取本周五
    if (!isSearch && !isFirst) {
      if (!(dayNum == 6 || dayNum == 0)) {
        var friday = new Date(day);
        friday.setDate(friday.getDate() - 7);
        day = turnDateToString(friday); //获取上周五
      }
    }
    var monday = getXDayString(day, 1);
    var sunday = getXDayString(day, 7);
    traDStr = "（统计数据 " + monday + "至" + sunday + "）";
  } else if (dealType == "monthDeal") {
    if (isPc == "none") {
      traDStr = "（统计数据 " + $(".mob-month-y").val() + "-" + $(".mob-month-m").val() + "）";
    } else {
      traDStr = "（统计数据 " + $(".month-y").val() + "-" + $(".month-m").val() + "）";
    }
  } else if (dealType == "yearDeal") {
    if (isPc == "none") {
      traDStr = "（统计数据 " + $(".mob-year-y").val() + "年）";
    } else {
      traDStr = "（统计数据 " + $(".year-y").val() + "年）";
    }
  }
  $('.tra-d').html(traDStr);
  $('.mob-date-detail').html(traDStr);
}

//获取成交概况数据
function getDealInfoData(id, plat) {
  var inter = $api["dayDealSurveyDay_new"];
  params = {}; // 合并参数
  if (dealType == "dayDeal") {
    inter = $api["dayDealSurveyDay_new"];
    var date;
    if (plat == "pc") {
      date = $("#deal-date").val()
    } else if (plat == "mob") {
      date = $("#mob-deal-date").val();
    };
    params = {
      TRADE_DATE: date
    };
  } else if (dealType == "weekDeal") {
    inter = $api['dayDealSurveyWeek_new'];
    var selDate;
    if (plat == "pc") {
      selDate = $("#deal-date").val()
    } else if (plat == "mob") {
      selDate = $("#mob-deal-date").val();
    };
    var monday = getXDayString(selDate, 1);
    var sunday = getXDayString(selDate, 7);
    params = {
      START_DATE: monday,
      END_DATE: sunday
    };
  } else if (dealType == "monthDeal") {
    inter = $api['dayDealSurveyMonth_new'];
    var inyear;
    if (plat == "pc") {
      inyear = $(".month-y").eq(0).val() + "-" + $(".month-m").eq(0).val()
    } else if (plat == "mob") {
      inyear = $(".month-y").eq(1).val() + "-" + $(".month-m").eq(1).val()
    };
    params = {
      TRADE_DATE: inyear
    };
  } else if (dealType == "yearDeal") {
    inter = $api['dayDealSurveyYear_new'];
    var inyear;
    if (plat == "pc") {
      inyear = $(".year-y").eq(0).val();
    } else if (plat == "mob") {
      inyear = $(".year-y").eq(1).val();
    }
    params = {
      TRADE_DATE: inyear
    };
  }
  var html = "";
  $(".deal-info" + id + " > tr > td:not(:first-child)").html("-");
  ajaxJsonp(inter, "get", params, function (res) {
    var result = res.result;
    for (var i = 0; i < result.length; i++) {
      var FUNDTYPE = result[i].PRODUCT_CODE;
      if (dealType == "dayDeal") {
        FUNDTYPE = result[i].PRODUCT_CODE
        if (FUNDTYPE == "ETF") { //ETF
          $(".deal-info" + id + " > tr:nth-child(1) > td:nth-child(2)").html(formatDecimal(result[i].SCALE, 2));
          $(".deal-info" + id + " > tr:nth-child(2) > td:nth-child(2)").html(formatDecimal(result[i].LIST_NUM, 0));
          $(".deal-info" + id + " > tr:nth-child(3) > td:nth-child(2)").html(formatDecimal(result[i].TRADE_VOL, 2));
          $(".deal-info" + id + " > tr:nth-child(4) > td:nth-child(2)").html(formatDecimal(result[i].TRADE_AMT, 2));
        } else if (FUNDTYPE == "LOF") { //LOF
          $(".deal-info" + id + " > tr:nth-child(1) > td:nth-child(3)").html(formatDecimal(result[i].SCALE, 2));
          $(".deal-info" + id + " > tr:nth-child(2) > td:nth-child(3)").html(formatDecimal(result[i].LIST_NUM, 0));
          $(".deal-info" + id + " > tr:nth-child(3) > td:nth-child(3)").html(formatDecimal(result[i].TRADE_VOL, 2));
          $(".deal-info" + id + " > tr:nth-child(4) > td:nth-child(3)").html(formatDecimal(result[i].TRADE_AMT, 2));
        }
        var dayDate = result[0].TRADE_DATE.substring(0, 10)
        if (plat == "pc") {
          $("#deal-date").val(dayDate);
          $('.tra-d').html("（统计数据 " + dayDate + "）");
        } else if (plat == "mob") {
          $("#mob-deal-date").val(dayDate);
          $('.tra-d').html("（统计数据 " + dayDate + "）");
        }
      } else if (dealType == "weekDeal") {
        var obj = {
          tScale: result[i].SCALE,
          txnum: result[i].LIST_NUM,
          amount: formatDecimal(result[i].TRADE_AMT, 4), //成交金额
          highVal: formatDecimal(result[i].HIGH_AMT, 4), //最高成交金额
          lowVal: formatDecimal(result[i].LOW_AMT, 4), //最低成交金额
          volume: formatDecimal(result[i].TRADE_VOL, 4), //成交量
          highVolume: formatDecimal(result[i].HIGH_VOL, 4), //最高成交量
          lowVolume: formatDecimal(result[i].LOW_VOL, 4), //最低成交量
          dates: result[i].WEEK_TRADE_DAYS //累积交易天数
        };
        setDealHtmlValue(id, FUNDTYPE, obj);
      } else if (dealType == "monthDeal") {

        var obj = {
          tScale: result[i].SCALE,
          txnum: result[i].LIST_NUM,
          amount: formatDecimal(result[i].TRADE_AMT, 4), //成交金额
          highVal: formatDecimal(result[i].M_HIGH_AMT, 4), //最高成交金额
          lowVal: formatDecimal(result[i].M_LOW_AMT, 4), //最低成交金额
          volume: formatDecimal(result[i].TRADE_VOL, 4), //成交量
          highVolume: formatDecimal(result[i].M_HIGH_VOL, 4), //最高成交量
          lowVolume: formatDecimal(result[i].M_LOW_VOL, 4), //最低成交量
          dates: result[i].TRADE_DAYS //累积交易天数
        };
        setDealHtmlValue(id, FUNDTYPE, obj);
      } else if (dealType == "yearDeal") {
        var obj = {
          tScale: result[i].SCALE,
          txnum: result[i].LIST_NUM,
          amount: formatDecimal(result[i].Y_TRADE_AMT, 4), //成交金额
          highVal: formatDecimal(result[i].Y_HIGH_AMT, 4), //最高成交金额
          lowVal: formatDecimal(result[i].Y_LOW_AMT, 4), //最低成交金额
          volume: formatDecimal(result[i].Y_TRADE_VOL, 4), //成交量
          highVolume: formatDecimal(result[i].Y_HIGH_VOL, 4), //最高成交量
          lowVolume: formatDecimal(result[i].Y_LOW_VOL, 4), //最低成交量
          dates: result[i].Y_TRADE_DAYS //累积交易天数
        };
        setDealHtmlValue(id, FUNDTYPE, obj);
      }
    }
  }, function (err) {
    console.log(err);
  });

}

function setDealHtmlValue(id, FUNDTYPE, obj) {
  if (FUNDTYPE == "ETF") { //ETF
    $(".deal-info" + id + " > tr:nth-child(1) > td:nth-child(2)").html(obj.tScale);
    $(".deal-info" + id + " > tr:nth-child(2) > td:nth-child(2)").html(obj.txnum);
    $(".deal-info" + id + " > tr:nth-child(3) > td:nth-child(2)").html(obj.amount);
    $(".deal-info" + id + " > tr:nth-child(4) > td:nth-child(2)").html(obj.highVal);
    $(".deal-info" + id + " > tr:nth-child(5) > td:nth-child(2)").html(obj.lowVal);
    $(".deal-info" + id + " > tr:nth-child(6) > td:nth-child(2)").html(obj.volume);
    $(".deal-info" + id + " > tr:nth-child(7) > td:nth-child(2)").html(obj.highVolume);
    $(".deal-info" + id + " > tr:nth-child(8) > td:nth-child(2)").html(obj.lowVolume);
    $(".deal-info" + id + " > tr:nth-child(9) > td:nth-child(2)").html(obj.dates);
    // 暂时隐藏最低最高成交量，成交金额
    $(".deal-info" + id + " > tr:nth-child(4)").css('display', 'none');
    $(".deal-info" + id + " > tr:nth-child(5)").css('display', 'none');
    $(".deal-info" + id + " > tr:nth-child(7)").css('display', 'none');
    $(".deal-info" + id + " > tr:nth-child(8)").css('display', 'none');
  } else if (FUNDTYPE == "LOF") { //LOF
    $(".deal-info" + id + " > tr:nth-child(1) > td:nth-child(3)").html(obj.tScale);
    $(".deal-info" + id + " > tr:nth-child(2) > td:nth-child(3)").html(obj.txnum);
    $(".deal-info" + id + " > tr:nth-child(3) > td:nth-child(3)").html(obj.amount);
    $(".deal-info" + id + " > tr:nth-child(4) > td:nth-child(3)").html(obj.highVal);
    $(".deal-info" + id + " > tr:nth-child(5) > td:nth-child(3)").html(obj.lowVal);
    $(".deal-info" + id + " > tr:nth-child(6) > td:nth-child(3)").html(obj.volume);
    $(".deal-info" + id + " > tr:nth-child(7) > td:nth-child(3)").html(obj.highVolume);
    $(".deal-info" + id + " > tr:nth-child(8) > td:nth-child(3)").html(obj.lowVolume);
    $(".deal-info" + id + " > tr:nth-child(9) > td:nth-child(3)").html(obj.dates);
    // 暂时隐藏最低最高成交量，成交金额
    $(".deal-info" + id + " > tr:nth-child(4)").css('display', 'none');
    $(".deal-info" + id + " > tr:nth-child(5)").css('display', 'none');
    $(".deal-info" + id + " > tr:nth-child(7)").css('display', 'none');
    $(".deal-info" + id + " > tr:nth-child(8)").css('display', 'none');
  }

}

// 做市商start
var baseParams = {
  pageNo: 1,
  beginPage: 1,
  pageCount: 0,
};
var proParams = {
  firmName: "",
  securityCode: "",
  pageNo: 1,
  beginPage: 1,
  pageCount: 0,
};
$(function () {
  /*做市商*/
  $("#maker .tab").on("click", function () {
    $(".tab").removeClass("active");
    $(this).addClass("active");
    var wrapId = $(this).attr("data");
    $(".maker-list-wrap").removeClass("active");
    $(wrapId).addClass("active");
    if (wrapId == "#pro-wrap") {
      $("#maker-search-inp").val("");
      proParams = {
        firmName: "",
        securityCode: "",
        pageNo: 1,
        beginPage: 1,
        pageCount: 0,
      };
      getProMakerData("#pro-wrap", ".pro-maker", 2);
    } else {
      baseParams = {
        pageNo: 1,
        beginPage: 1,
        pageCount: 0,
      };
      getMainMakerData("#main-maker", ".main-maker");
    }
  });

  $("#pro-wrap .maker-search").on("click", function () {
    var searStr = $.trim($("#maker-search-inp").val());
    proParams = {
      firmName: "",
      securityCode: "",
      pageNo: 1,
      beginPage: 1,
      pageCount: 0,
    };
    var tes = /^\d{6}$/;
    if (tes.test(searStr)) {
      proParams.securityCode = searStr;
    } else {
      proParams.firmName = searStr;
    }
    getProMakerData("#pro-wrap", ".pro-maker", 2);
  });

  $("#maker .mobile-tab-wrap .maker-tab").on("click", function () {
    $("#maker .mobile-tab-wrap .maker-tab").removeClass("active");
    $(this).addClass("active");
    baseParams = {
      pageNo: 1,
      beginPage: 1,
      pageCount: 0,
    };
    $("#main-maker-mob").show();
    $("#normal-maker").hide();
    getMainMakerData("#main-maker", ".main-maker");
  });

  getMainMakerData("#main-maker", ".main-maker");

  // 搜索框提示
  $(document).on("click", function () {
    searchMaker.hide();
  });

  //下载导出
  $("#maker .exp-exc").on("click", function () {
    var par = {
      firmName: proParams.firmName,
      securityCode: proParams.securityCode,
    };
    var url = $api.exportExcelFundData;
    for (var key in par) {
      url += "&" + key + "=" + par[key];
    }

    var target = $("#pro-wrap")[0].style.display;
    if (target == "none") {
      var url = $api.exportExcelJjzssData;
    } else {
      var url = $api.exportExcelJjcpzssData;
      for (var key in par) {
        url += "&" + key + "=" + par[key];
      }
    }
    var link = document.createElement("a");
    //设置下载的文件名
    link.download = "excel";
    link.style.display = "none";
    //设置下载路径
    link.href = url;
    //触发点击
    document.body.appendChild(link);
    link.click();
    //移除节点
    document.body.removeChild(link);
  });
});

//基金做市商
function getMainMakerData(parentId, listObj) {
  var params = {
    "pageHelp.cacheSize": 1,
    "pageHelp.pageSize": 5,
    "pageHelp.pageNo": baseParams.pageNo,
    "pageHelp.beginPage": baseParams.beginPage,
    "pageHelp.endPage": 1,
  };
  ajaxJsonp(
    $api.makerUrl,
    "GET",
    params,
    function (res) {
      var result = res.result;
      var html =
        "<li class='maker-list-head'>" +
        "<div>编号</div>" +
        "<div>做市商名称（按首字母排序）</div>" +
        "</li>";
      if (result) {
        for (var i = 0; i < result.length; i++) {
          html +=
            "<li class='maker-list-item' style='height:72px;'>" +
            "<div>" +
            result[i].NUM +
            "</div>" +
            "<div>" +
            result[i].FIRM_NAME +
            "</div>" +
            "</li>";
        }
        $(".com-pagination").show();
      }

      if (baseParams.pageCount == 0) {
        baseParams.pageCount = res.pageHelp.pageCount;
        var pageHtml =
          '<li><a class="pagination-pre blur" href="javascript:;"><i class="fa fa-angle-left"></i></a></li>';
        for (var j = 0; j < baseParams.pageCount; j++) {
          if (j < 3) {
            pageHtml += '<li><a class="page';
            if (j == 0) {
              pageHtml += " active";
            }
            pageHtml += '" href="javascript:;">' + (j + 1) + "</a></li>";
          } else {
            pageHtml += '<li><a class="page';
            pageHtml +=
              '" style="display:none" href="javascript:;">' +
              (j + 1) +
              "</a></li>";
          }
        }
        pageHtml +=
          '<li><a class="pagination-next" href="javascript:;"><i class="fa fa-angle-right"></i></a></li>';
        if (baseParams.pageCount <= 1) {
          $(parentId + " .com-pagination").html();
        } else {
          $(parentId + " .com-pagination").html(pageHtml);
        }
      }
      $(listObj).html(html);
      bindTurnPage(parentId, listObj, baseParams, 0);
      $("#pro-wrap").hide();
      $("#fund-wrap").show();
    },
    function (err) {
      console.log(err);
    }
  );
}


//基金产品做市商
function getProMakerData(parentId, listObj, type) {
  var params = {
    "pageHelp.cacheSize": 1,
    "pageHelp.pageSize": 5,
    "pageHelp.pageNo": proParams.pageNo,
    firmName: proParams.firmName,
    securityCode: proParams.securityCode,
    "pageHelp.beginPage": proParams.beginPage,
    "pageHelp.endPage": 1,
  };
  ajaxJsonp(
    $api.proMaker,
    "GET",
    params,
    function (res) {
      var result = res.result;

      var html =
        "<li class='maker-list-head'>" +
        "<div>基金代码</div>" +
        "<div>基金扩位简称</div>" +
        "<div>做市商名称</div>" +
        "<div>做市服务类型</div>" +
        "</li>";
      var html2 =
        "<thead><tr>" +
        "<td>基金代码</td>" +
        "<td>基金扩位简称</td>" +
        "<td>做市商名称</td>" +
        "<td>做市服务类型</td>" +
        "</tr></thead>" +
        "<tbody class='mob-trans-overv-tbody'>";
      if (result.length > 0) {
        for (var i = 0; i < result.length; i++) {
          html +=
            "<li class='maker-list-item'>" +
            "<div>" +
            result[i].SECURITY_CODE +
            "</div>" +
            "<div>" +
            result[i].SEC_NAME_FULL +
            "</div>" +
            "<div>" +
            result[i].FIRM_NAME +
            "</div>" +
            "<div>" +
            result[i].SERVICE_TYPE +
            "</div>" +
            "</li>";
          html2 +=
            "<tr><td >" +
            result[i].SECURITY_CODE +
            "</td>" +
            "<td>" +
            result[i].SEC_NAME_FULL +
            "</td>" +
            "<td style='text-align:left'>" +
            result[i].FIRM_NAME +
            "</td>" +
            "<td>" +
            result[i].SERVICE_TYPE +
            "</td></tr>";
        }
        html2 += "</tbody>";
        if (proParams.pageCount == 0) {
          proParams.pageCount = res.pageHelp.pageCount;
          var pageHtml =
            '<li><a class="pagination-pre blur" href="javascript:;"><i class="fa fa-angle-left"></i></a></li>';
          for (var j = 0; j < proParams.pageCount; j++) {
            pageHtml += "<li>";
            if (j == 0) {
              pageHtml += '<a class="page active"';
            } else {
              pageHtml += '<a class="page"';
            }
            if (j > 2 && j < proParams.pageCount - 1) {
              pageHtml += ' style="display:none;"';
            }
            pageHtml += ' "href="javascript:;">' + (j + 1) + "</a></li>";

            if (proParams.pageCount >= 4 && j == 0) {
              pageHtml +=
                ' <li><a id="prePlaceHolder" style="display:none" "href="javascript:;">' +
                "..." +
                "</a></li>";
            }
            if (proParams.pageCount >= 4 && j == proParams.pageCount - 2) {
              pageHtml +=
                ' <li><a id="nextPlaceHolder" "href="javascript:;">' +
                "..." +
                "</a></li>";
            }
          }
          pageHtml +=
            '<li><a class="pagination-next" href="javascript:;"><i class="fa fa-angle-right"></i></a></li>';
          $(parentId + " .com-pagination").html(pageHtml);
        }
        bindTurnPage(parentId, listObj, proParams, type);
        $(".com-pagination").show();
      } else {
        html += "<li class='maker-list-item'>暂无数据</li>";
        html2 += "<tr><td colspan='4'>暂无数据</td></tr></tbody>";
        $(".com-pagination").hide();
      }
      $(listObj).html(html);
      $(".pro-maker-mob").html(html2);
      $("#fund-wrap").hide();
      $("#pro-wrap").show();
      if (result.length == 0) {
        $(".content-null-prompt").show();
      } else {
        $(".content-null-prompt").hide();
      }
    },
    function (err) {
      console.log(err);
    }
  );
}

/**（做市商）
 * 绑定翻页事件
 * @param parentId
 * @param paramObj
 */
function bindTurnPage(parentId, listObj, paramObj, type) {  // type=0,基金做市商;type=2,基金产品做市商
  var pageObj = $(parentId + " .page");
  pageObj.off("click").on("click", function () {
    paramObj.pageNo = parseInt($(this).html());
    paramObj.beginPage = paramObj.pageNo;
    hidePage(pageObj, paramObj.pageCount, paramObj.pageNo);
    changePageStyle(parentId, paramObj);
    defaultPageChoose(pageObj, paramObj);
    pageObj.removeClass("active");
    $(this).addClass("active");
    if (type == 0) {
      getMainMakerData(parentId, listObj);
      baseParams = paramObj;
    } else {
      getProMakerData(parentId, listObj, type);
      proParams = paramObj;
    }
  });
  $(parentId + " .pagination-pre")
    .off("click")
    .on("click", function () {
      if (paramObj.pageNo > 1) {
        paramObj.pageNo = paramObj.pageNo - 1;
        paramObj.beginPage = paramObj.pageNo;
        hidePage(pageObj, paramObj.pageCount, paramObj.pageNo);
        changePageStyle(parentId, paramObj);
        defaultPageChoose(pageObj, paramObj);
        pageObj.removeClass("active");
        pageObj.eq(paramObj.pageNo - 1).addClass("active");
        if (type == 0) {
          getMainMakerData(parentId, listObj);
          baseParams = paramObj;
        } else {
          getProMakerData(parentId, listObj, type);
          proParams = paramObj;
        }
      }
    });
  $(parentId + " .pagination-next")
    .off("click")
    .on("click", function () {
      if (paramObj.pageNo < paramObj.pageCount) {
        paramObj.pageNo = paramObj.pageNo + 1;
        paramObj.beginPage = paramObj.pageNo;
        hidePage(pageObj, paramObj.pageCount, paramObj.pageNo);
        changePageStyle(parentId, paramObj);
        defaultPageChoose(pageObj, paramObj);
        pageObj.removeClass("active");
        pageObj.eq(paramObj.pageNo - 1).addClass("active");
        if (type == 0) {
          getMainMakerData(parentId, listObj);
          baseParams = paramObj;
        } else {
          getProMakerData(parentId, listObj, type);
          proParams = paramObj;
        }
      }
    });
}

//基金做市商翻页只显示三页选项
function defaultPageChoose(pageObj, paramObj) {
  var key = $(".active").attr("data");
  if (key === "#fund-wrap") {
    pageObj.hide();
    pageObj.eq(paramObj.pageNo - 2).show();
    pageObj.eq(paramObj.pageNo).show();
    pageObj.eq(paramObj.pageNo - 1).show();
    if (paramObj.pageNo === paramObj.pageCount) {
      pageObj.eq(paramObj.pageNo - 3).show();
    }
    if (paramObj.pageNo === 1) {
      pageObj.eq(paramObj.pageNo + 1).show();
      if (paramObj.pageCount > 3) {
        pageObj.eq(paramObj.pageCount - 1).hide();
      }
    }
  }
}

//点击左右翻页箭头时动态改变箭头样式
function changePageStyle(parentId, paramObj) {
  if (paramObj.pageNo > 1) {
    $(parentId + " .pagination-pre").removeClass("blur");
  } else {
    $(parentId + " .pagination-pre").addClass("blur");
  }
  if (paramObj.pageNo >= paramObj.pageCount) {
    $(parentId + " .pagination-next").addClass("blur");
  } else {
    $(parentId + " .pagination-next").removeClass("blur");
  }
}

//隐藏分页项
function hidePage(pageObj, pageCount, pageNo) {
  var key = $(".active").attr("data"); //在基金产品做事商上有效
  if (key === "#pro-wrap") {
    for (j = 1; j < pageCount - 1; j++) {
      pageObj.eq(j).attr("style", "display:none");
    }
    pageObj.eq(pageNo - 2).attr("style", "display:block");
    pageObj.eq(pageNo - 1).attr("style", "display:block");
    pageObj.eq(pageNo).attr("style", "display:block");
    if (pageNo - 2 > 1) {
      $("#prePlaceHolder").show();
      //$("#prePlaceHolder-mob").show()
    } else {
      $("#prePlaceHolder").hide();
      //$("#prePlaceHolder-mob").hide()
    }
    if (pageNo < pageCount - 2) {
      $("#nextPlaceHolder").show();
      //$("#nextPlaceHolder-mob").show()
    } else {
      $("#nextPlaceHolder").hide();
      //$("#nextPlaceHolder-mob").hide()
    }
  }
}

// ==========  基金产品做市商搜索框部分 ===========
var searchListData = [];
var makerData = [];
var searchMaker = $("#searchAppendMaker");

ajaxJsonp(
  $api.proMakerNoPagination,
  "GET",
  {},
  function (res) {
    var result = res.result;
    for (var i = 0; i < result.length; i++) {
      if (result[i].FIRM_NAME != "-" && result[i].FIRM_NAME != null)
        makerData.push(result[i].FIRM_NAME.trim());
    }
    makerData = unique(makerData);
    getElmData(makerData, searchMaker);
  },
  function (err) {
    console.log(err);
  }
);
// 提示框内容
function getElmData(arrayData, elm, kw, search) {
  if (search) {
    var html = "";
    for (var i = 0; i < arrayData.length; i++) {
      if (arrayData[i].search(kw) >= 0) {
        html +=
          '<div style="text-overflow: ellipsis;white-space: nowrap;overflow: hidden;" class="searchItem"  onclick="getValue(this);">' +
          arrayData[i] +
          "</div>";
      }
    }
    elm.html(html);
    return;
  }
  var htmlContent = "";
  for (var i = 0; i < arrayData.length; i++) {
    htmlContent +=
      '<div style="text-overflow: ellipsis;white-space: nowrap;overflow: hidden;" class="searchItem"  onclick="getValue(this);">' +
      arrayData[i] +
      "</div>";
  }
  elm.html(htmlContent);
}
// 数组排序去重
function unique(arr, prop) {
  if (!Array.isArray(arr)) {
    console.log("type error!");
    return;
  }
  arr = arr.sort(function (a, b) {
    return a.localeCompare(b, "zh");
  });
  var arrry = [arr[0]];
  for (var i = 1; i < arr.length; i++) {
    if (arr[i] !== arr[i - 1]) {
      arrry.push(arr[i]);
    }
  }
  return arrry;
}
// 搜索框模糊查询
function makerKeyup(obj) {
  var kw = $(obj).val().trim();
  var elm = searchMaker;
  if (kw == "") {
    getElmData(makerData, elm);
    elm.hide();
    return false;
  }
  getElmData(makerData, elm, kw, true);
  elm.show();
  if (elm.html() == "") {
    elm.hide();
  }
}

// 点击提示赋值input
function getValue(obj, id) {
  var value = obj.innerText;
  var elm = $(obj).parent().prev().prev();
  elm.val(value);
  makerKeyup(elm);
}

// 下拉按钮点击事件
function makerClick(obj) {
  window.event.stopPropagation();
  var value = $("#maker-search-inp").val().trim();
  if (value == "") {
    getElmData(makerData, searchMaker);
  }
  var elm = searchMaker;
  if (elm.prop("style").display === "block" || elm.html() == "")
    return elm.hide();
  elm.show();
}
// 做市商end

// 市场数据 - 基金产品明细表
// 小数点处理
function addToFixed(d, fix) {
  if (d == null || d == undefined || d == "null" || "" == d || "-" == d) {
    return "-";
  } else if (d == '0') {
    return d;
  } else {
    return parseFloat(d).toFixed(fix)
  }
}

function fundDetail(page) {
  var listParams = {
    "pageHelp.cacheSize": 1,
    "pageHelp.pageSize": 25,
    "pageHelp.pageNo": 1,
    "pageHelp.beginPage": page,
    "pageHelp.endPage": page,
    "type": "inParams"
  }
  var countPage;
  ajaxJsonp($api.fundDetail, "get", listParams, function (res) {
    $(".total-fund").html(res.pageHelp.total);
    var result = res.result;
    var html = "";
    if (result.length > 0) {
      for (var i = 0; i < result.length; i++) {
        html += '<tr><td>' + result[i].FUND_CODE + '</td><td>' +
          result[i].FUND_ABBR + '</td><td>' +
          result[i].FUND_EXPAND_ABBR + '</td><td>' +
          addToFixed(result[i].SCALE, 4) + '</td><td>' +
          addToFixed(result[i].DAY_SCALE_CHANGE, 2) + '</td><td>' +
          addToFixed(result[i].MONTH_SCALE_CHANGE, 2) + '</td><td>' +
          addToFixed(result[i].YEAR_SCALE_CHANGE, 2) + '</td></tr>'
      }
      var date = result[0].TRADE_DATE
      $('.detail-time').text('（统计数据 ' + date.substring(0, 4) + '-' + date.substring(4, 6) + '-' + date.substring(6, 8) + '）')
    } else {
      html = "<tr><td colspan='7'>暂无数据</td></tr>"
    }
    $('.fund-detail-item').html(html)
    countPage = res.pageHelp.pageCount;
    if (countPage > 1) {
      Page.navigation('#fundDetail-pag', countPage, page, 'fundDetail', 'com-pagination', 7, ['']);
    } else {
      $('#fundDetail-pag').hide();
    }
  }, function (err) {
    console.log(err)
  });
}
