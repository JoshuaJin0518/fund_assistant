var inter_pre = "//query.sse.com.cn/";
var sseSite = "//www.sse.com.cn";
//var yhq = window.location.protocol+"http://yunhq.sse.com.cn:32041/";
var yhq =
  location.protocol == "http:"
    ? "//yunhq.sse.com.cn:32041/"
    : "//yunhq.sse.com.cn:32042/";

var api_index_market_overview = inter_pre + "commonQuery.do"; //首页-市场数据-基金市场总览
var api_index_fund_overview = inter_pre + "commonQuery.do"; //首页-市场数据-每日基金概况
var $api = {
  makerUrl:
    inter_pre +
    "commonQuery.do?isPagination=true&sqlId=COMMON_SSE_CP_JJ_JJZSSLB_JJZSSLB", //做市商
  proMaker:
    inter_pre +
    "commonQuery.do?isPagination=true&sqlId=COMMON_SSE_CP_JJ_JJZSSLB_JJCPZSSLB", //产品做市商
  proMakerNoPagination:
    inter_pre + "commonQuery.do?sqlId=COMMON_SSE_CP_JJ_JJZSSLB_JJCPZSSLB", //产品做市商 无分页
  fundMakerUrl:
    inter_pre +
    "commonQuery.do?isPagination=true&sqlId=COMMON_JJZWZ_JJLB_JJXQ_ZSS_L",
  marketData: inter_pre + "commonQuery.do?sqlId=COMMON_JJZWZ_SY_SCSJ_JJSCZL_C", //市场数据
  marketDayFund:
    inter_pre + "commonQuery.do?sqlId=COMMON_JJZWZ_SY_SCSJ_MRJJQK_C", //市场数据
  dayFund: inter_pre + "commonQuery.do?sqlId=COMMON_SSE_SJ_GPSJ_CJGK_DAYCJGK_C", //市场数据
  newFund: inter_pre + "commonQuery.do?sqlId=COMMON_JJZWZ_SY_ZXJJ_JQFXSSJJ_L", //发行基金
  fundFilterType: inter_pre + "commonQuery.do?sqlId=COMMON_JJZWZ_JJLB_JJLX_C", //基金类型
  getFundList:
    inter_pre + "commonQuery.do?isPagination=true&sqlId=COMMON_JJZWZ_JJLB_L", //基金列表
  getFundListNoPagination:
    inter_pre + "commonQuery.do?sqlId=COMMON_JJZWZ_JJLB_L", //基金列表无分页
  exportExcelFundData:
    inter_pre + "security/fund/exportExcelFundData.do?isPagination=true", //导出基金列表
  exportExcelFundData_new: inter_pre + "commonExcelDd.do?", //导出基金列表
  exportExcelJjzssData:
    inter_pre + "commonExcelDd.do?sqlId=COMMON_SSE_CP_JJ_JJZSSLB_JJZSSLB", //导出基金做市商
  exportExcelJjcpzssData:
    inter_pre + "commonExcelDd.do?sqlId=COMMON_SSE_CP_JJ_JJZSSLB_JJCPZSSLB", //导出基金产品做市商
  fundBaseInfo:
    inter_pre + "commonQuery.do?sqlId=COMMON_JJZWZ_JJLB_JJXQ_JBXX_C", //基本信息
  fundDisclosure:
    inter_pre + "infodisplay/queryBulletinFundNew.do?isPagination=true", //基金信息披露
  dealInfo: inter_pre + "security/fund/queryAllQuatAbelNew.do", //成交概况
  dealInfo_newday:
    inter_pre + "commonQuery.do?sqlId=COMMON_SSE_CP_GPJCTPZ_GPLB_CJGK_MRGK_C", //成交概况_2021新
  dealInfo_newmonth:
    inter_pre + "commonQuery.do?sqlId=COMMON_SSE_CP_GPJCTPZ_GPLB_CJGK_YDGK_C", //成交概况_2021新
  dealInfo_newyear:
    inter_pre + "commonQuery.do?sqlId=COMMON_SSE_CP_GPJCTPZ_GPLB_CJGK_NDGK_C", //成交概况_2021新
  dealScale:
    inter_pre + "commonQuery.do?sqlId=COMMON_JJZWZ_JJLB_JJXQ_CJGK_JJGM_C", //成交概况基金规模
  //scaleInfoByDate: inter_pre + "commonQuery.do?isPagination=true&sqlId=COMMON_JJZWZ_JJLB_JJXQ_JJGM_SEARCH_L",//基金规模时间查询
  scaleInfoDownload:
    inter_pre + "security/fund/downloadFundScaleList.do?isPagination=true", //基金规模下载
  indexIntroduce:
    inter_pre + "commonSoaQuery.do?isPagination=false&sqlId=DB_SZZSLB_ZSLB", //指数介绍
  sgInfo:
    inter_pre +
    "commonQuery.do?isPagination=false&sqlId=COMMON_SSE_CP_JJLB_ETFJJGK_GGSGSHQD_JBXX_C", //申购赎回清单-基本信息
  sgDonload: inter_pre + "etfDownload/downloadETF2Bulletin.do?", //申购赎回清单下载
  msciInfo:
    inter_pre +
    "commonQuery.do?isPagination=false&sqlId=COMMON_SSE_CP_JJLB_ETFJJGK_GGSGSHQD_COMPONENT_C", //成分股信息
  getScaleList:
    inter_pre +
    "commonQuery.do?isPagination=true&sqlId=COMMON_JJZWZ_JJLB_JJXQ_JJGM_CKLSGM_L", //基金历史规模
  marketTotalData:
    inter_pre + "commonQuery.do?sqlId=COMMON_JJZWZ_SY_SCSJ_JJSCZL_C", //市场总览
  //marketBaseInfo:inter_pre + "commonQuery.do?sqlId=COMMON_JJZWZ_SCSJ_JJSCZL_JCXX_C",//市场总览-基础信息
  marketFundScale:
    inter_pre + "commonQuery.do?sqlId=COMMON_JJZWZ_SCSJ_JJSCZL_JJGM_C", //市场总览-基金规模
  //dayDeal:inter_pre + "commonQuery.do?sqlId=COMMON_JJZWZ_SCSJ_CJGK_DAYCJGK_C",//每日成交概况
  //weekDeal:inter_pre + "commonQuery.do?sqlId=COMMON_SSE_SJ_GPSJ_CJGK_WEEKCJGK_C",//每周成交概况
  //monthDeal:inter_pre + "commonQuery.do?sqlId=COMMON_JJZWZ_SCSJ_CJGK_MONTHCJGK_C",//每月成交概况
  //yearDeal:inter_pre + "commonQuery.do?sqlId=COMMON_JJZWZ_SCSJ_CJGK_YEARCJGK_C",//每年成交概况
  exportDeal: inter_pre + "security/fund/exportFundTransactionOverviewData.do?", //成交概况导出 - old
  dayDeal: inter_pre + "commonQuery.do?sqlId=COMMON_SSE_SJ_GPSJ_CJGK_DAYCJGK_C", //每日成交概况
  weekDeal:
    inter_pre + "commonQuery.do?sqlId=COMMON_SSE_SJ_GPSJ_CJGK_WEEKCJGK_C", //每周成交概况
  monthDeal:
    inter_pre + "commonQuery.do?sqlId=COMMON_SSE_SJ_GPSJ_CJGK_MONTHCJGK_C", //每月成交概况
  yearDeal:
    inter_pre + "commonQuery.do?sqlId=COMMON_SSE_SJ_GPSJ_CJGK_YEARCJGK_C", //每年成交概况
  dayFundScale:
    inter_pre + "commonQuery.do?sqlId=COMMON_JJZWZ_SCSJ_CJGK_JJGM_C", //每日基金情况基金规模
  dayHomeFundScale:
    inter_pre + "commonQuery.do?sqlId=COMMON_JJZWZ_SCSJ_CJGK_JJGM_DAY_C", //每日基金情况基金规模 - Home
  siteSearch: inter_pre + "search/getSearchResult.do?", //全文检索
  siteSearchDoc: inter_pre + "search/getESSearchDoc.do?", //全文检索-替换接口
  fundNotice: inter_pre + "infodisplay/queryBulletinFundNew2.do?", //基金公司公告
  fundNoticeNew: inter_pre + "commonQuery.do?sqlId=COMMON_PL_JJXX_JJGG_L", //基金公司公告 新
  fundNoticeNew1: inter_pre + "commonQuery.do?sqlId=COMMON_PL_JJXX_JJGG_NEW_L", //基金公司公告 新
  openFund:
    inter_pre + "commonQuery.do?sqlId=COMMON_SSE_FUND_LOF_NETVALUE_CX_S", //上市开放式基金 LOF （已下线）
  openFundNew:
    inter_pre + "commonQuery.do?sqlId=COMMON_SSE_CP_JJ_LOF_SSKFSJJJZ_L", //上市开放式基金 LOF (新)
  FJFund:
    inter_pre + "commonQuery.do?sqlId=COMMON_SSE_FUND_FJLOF_NETVALUE_CX_S", //分级LOF基金（已下线）
  fundGP: inter_pre + "commonQuery.do?sqlId=COMMON_JJZWZ_SY_SCSJ_GP_C", //挂牌数 - New
  fundDetail:
    inter_pre +
    "commonQuery.do?isPagination=true&sqlId=COMMON_JJZWZ_SCSJ_CJGK_JJCPMXB_L", // 市场数据 - 基金产品明细表 - New
  // marketTotalDataNew: inter_pre + "commonQuery.do?sqlId=COMMON_JJZWZ_SY_SCSJ_JJSCZL",//市场数据 - 基金市场总览 - New
  exportDeal_day:
    inter_pre + "commonExcelDd.do?sqlId=COMMON_JJZWZ_SCSJ_DAY_CJGK_L", //日成交概况导出 -new
  exportDealSurvey_day:
    inter_pre + "commonExcelDd.do?sqlId=COMMON_JJZWZ_SY_MRJJQK_L", //日成交概况导出_new2021新
  exportDeal_week:
    inter_pre + "commonExcelDd.do?sqlId=COMMON_JJZWZ_SCSJ_WEEK_CJGK_L", //周成交概况导出 -new
  exportDealSurvey_week:
    inter_pre + "commonExcelDd.do?sqlId=COMMON_JJZWZ_SCSJ_MZCJGK_L", //周成交概况导出_new2021新
  exportDeal_month:
    inter_pre + "commonExcelDd.do?sqlId=COMMON_JJZWZ_SCSJ_MONTH_CJGK_L", //月成交概况导出 -new
  exportDealSurvey_month:
    inter_pre + "commonExcelDd.do?sqlId=COMMON_JJZWZ_SCSJ_MYCJGK_L", //月成交概况导出_new2021新
  exportDeal_year:
    inter_pre + "commonExcelDd.do?sqlId=COMMON_JJZWZ_SCSJ_YEAR_CJGK_L", //年成交概况导出 -new
  exportDealSurvey_year:
    inter_pre + "commonExcelDd.do?sqlId=COMMON_JJZWZ_SCSJ_MNCJGK_L", //年成交概况导出_new2021新
  marketDataNew: inter_pre + "commonQuery.do?sqlId=COMMON_JJZWZ_SY_SCSJ_JJSCZL", //市场数据 - 基金市场总览 - New
  marketData_New: inter_pre + "commonQuery.do?sqlId=COMMON_JJZWZ_SY_JJSCZL", //市场数据 - 基金市场总览 - New2022新
  dayDeal_new: inter_pre + "commonQuery.do?sqlId=COMMON_JJZWZ_SCSJ_DAY_CJGK_L", //日成交概况 -new
  dayDealSurveyDay_new:
    inter_pre + "commonQuery.do?sqlId=COMMON_JJZWZ_SY_MRJJQK_L", //日成交概况_new2021新
  weekDeal_new:
    inter_pre + "commonQuery.do?sqlId=COMMON_JJZWZ_SCSJ_WEEK_CJGK_L", //周成交概况 -new
  dayDealSurveyWeek_new:
    inter_pre + "commonQuery.do?sqlId=COMMON_JJZWZ_SCSJ_MZCJGK_L", //周成交概况_new2021新
  monthDeal_new:
    inter_pre + "commonQuery.do?sqlId=COMMON_JJZWZ_SCSJ_MONTH_CJGK_L", //月成交概况 -new
  dayDealSurveyMonth_new:
    inter_pre + "commonQuery.do?sqlId=COMMON_JJZWZ_SCSJ_MYCJGK_L", //月成交概况_new2021新
  yearDeal_new:
    inter_pre + "commonQuery.do?sqlId=COMMON_JJZWZ_SCSJ_YEAR_CJGK_L", //年成交概况 -new
  dayDealSurveyYear_new:
    inter_pre + "commonQuery.do?sqlId=COMMON_JJZWZ_SCSJ_MNCJGK_L", //年成交概况_new2021新
  dayDealSurvey: inter_pre + "commonQuery.do?sqlId=COMMON_JJZWZ_SY_MRJJQK_L", //日成交概况_2021新
};

/**
 * 通用ajax
 * @param url
 * @param method
 * @param params
 * @param callBack
 * @param errorBack
 */
function comAjax(url, method, params, callBack, errorBack) {
  $.ajax({
    url: url,
    method: method,
    data: params,
    cache: false,
    dataType: "json",
    success: function (data) {
      callBack(data);
    },
    error: function (data) {
      errorBack(data);
    },
  });
}

/**
 * 跨域ajax
 * @param url
 * @param method
 * @param params
 * @param callBack
 * @param errorBack
 */
function ajaxJsonp(url, method, params, callBack, errorBack) {
  $.ajax({
    url: url,
    method: method,
    data: params,
    cache: false,
    dataType: "jsonp",
    jsonp: "jsonCallBack",
    //jsonpCallback:'jsonpCallback', //获取数据的函数
    success: function (data) {
      callBack(data);
    },
    error: function (data) {
      errorBack(data);
    },
  });
}

/**
 * 跨域ajax
 * @param url
 * @param method
 * @param params
 * @param callBack
 * @param errorBack
 */
function ajaxJsonp2(url, method, params, callBack, errorBack) {
  $.ajax({
    url: url,
    method: method,
    data: params,
    cache: false,
    dataType: "jsonp",
    jsonp: "callback",
    //jsonpCallback:'jsonpCallback', //获取数据的函数
    success: function (data) {
      callBack(data);
    },
    error: function (data) {
      errorBack(data);
    },
  });
}

//function loadJs(url){
//    var body = document.getElementsByTagName('body').item(0);
//    var script= document.createElement("script");
//    script.type = "text/javascript";
//    script.src=url;
//    body.appendChild(script);
//}

